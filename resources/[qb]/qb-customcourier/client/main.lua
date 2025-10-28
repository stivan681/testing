local QBCore = exports['qb-core']:GetCoreObject()

local jobState = {
    active = false,
    deliveriesAssigned = 0,
    currentLocation = nil,
    ped = nil,
    deliveryBlip = nil,
    packageObject = nil,
    busy = false,
    lastVehicle = nil
}

local function hashModel(model)
    if type(model) ~= 'string' then return model end
    if joaat then
        return joaat(model)
    end
    if GetHashKey then
        return GetHashKey(model)
    end
    return model
end

if Config.VehicleRequirement and Config.VehicleRequirement.models then
    for key, model in pairs(Config.VehicleRequirement.models) do
        Config.VehicleRequirement.models[key] = hashModel(model)
    end
end

local function loadAnimDict(dict)
    if not dict or dict == '' then return end
    RequestAnimDict(dict)
    while not HasAnimDictLoaded(dict) do
        Wait(10)
    end
end

local function loadModel(model)
    model = hashModel(model)
    if not IsModelInCdimage(model) then return false end
    RequestModel(model)
    while not HasModelLoaded(model) do
        Wait(10)
    end
    return model
end

local function spawnJobPed()
    if jobState.ped then
        if DoesEntityExist(jobState.ped) then return jobState.ped end
        jobState.ped = nil
    end

    local pedModel = loadModel(Config.JobPed.model)
    if not pedModel then return nil end

    local coords = Config.JobPed.coords
    local ped = CreatePed(0, pedModel, coords.x, coords.y, coords.z - 1.0, coords.w, false, true)
    SetEntityInvincible(ped, true)
    SetEntityHeading(ped, coords.w)
    SetBlockingOfNonTemporaryEvents(ped, true)
    FreezeEntityPosition(ped, true)
    TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_CLIPBOARD', 0, true)
    jobState.ped = ped
    SetModelAsNoLongerNeeded(pedModel)

    local success, targetExport = pcall(function()
        return exports['qb-target']
    end)

    if success and Config.UseTarget then
        targetExport:AddTargetEntity(ped, {
            options = {
                {
                    icon = Config.TargetIcon,
                    label = Config.TargetLabel,
                    action = function()
                        TriggerServerEvent('qb-customcourier:server:StartJob')
                    end,
                    canInteract = function()
                        local player = QBCore.Functions.GetPlayerData()
                        if not player or not player.job then return false end
                        if Config.RequiresDuty and not player.job.onduty then return false end
                        return player.job.name == Config.JobName and not jobState.active
                    end
                }
            },
            distance = Config.TargetDistance
        })
    else
        CreateThread(function()
            while DoesEntityExist(ped) do
                local sleep = 1000
                local playerPed = PlayerPedId()
                local playerCoords = GetEntityCoords(playerPed)
                local distance = #(playerCoords - vector3(coords.x, coords.y, coords.z))

                if distance < 10.0 then
                    sleep = 0
                    DrawMarker(2, coords.x, coords.y, coords.z + 0.1, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.3, 0.3, 0.2, 255, 200, 0, 155, false, false, false, true)
                    if distance < 1.5 then
                        QBCore.Functions.DrawText3D(coords.x, coords.y, coords.z + 1.0, '~g~E~w~ - '..Config.TargetLabel)
                        if IsControlJustReleased(0, 38) then
                            TriggerServerEvent('qb-customcourier:server:StartJob')
                            Wait(1000)
                        end
                    end
                end

                Wait(sleep)
            end
        end)
    end

    return ped
end

local function clearWaypoint()
    SetWaypointOff()
end

local function setWaypoint(coords)
    SetNewWaypoint(coords.x, coords.y)
end

local function removeDeliveryBlip()
    if jobState.deliveryBlip and DoesBlipExist(jobState.deliveryBlip) then
        SetBlipRoute(jobState.deliveryBlip, false)
        RemoveBlip(jobState.deliveryBlip)
    end
    jobState.deliveryBlip = nil
end

local function setDeliveryBlip(location)
    removeDeliveryBlip()
    if not Config.RouteBlip.enabled then return end
    local coords = location.coords
    local blip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(blip, Config.RouteBlip.sprite or 1)
    SetBlipColour(blip, Config.RouteBlip.color or 5)
    SetBlipScale(blip, Config.RouteBlip.scale or 1.0)
    SetBlipRoute(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentString((location.label or 'Delivery') .. ' Drop-off')
    EndTextCommandSetBlipName(blip)
    jobState.deliveryBlip = blip
end

local function deletePackageProp()
    if jobState.packageObject and DoesEntityExist(jobState.packageObject) then
        DeleteEntity(jobState.packageObject)
    end
    jobState.packageObject = nil
end

local function attachPackageProp(ped)
    deletePackageProp()
    local propModel = Config.PackageProp and Config.PackageProp.model
    if not propModel then return end
    propModel = hashModel(propModel)
    RequestModel(propModel)
    while not HasModelLoaded(propModel) do
        Wait(5)
    end
    local coords = GetEntityCoords(ped)
    local obj = CreateObject(propModel, coords.x, coords.y, coords.z + 0.2, true, true, true)
    local bone = Config.PackageProp.bone or 60309
    local offset = Config.PackageProp.offset or vector3(0.0, 0.0, 0.0)
    local rotation = Config.PackageProp.rotation or vector3(0.0, 0.0, 0.0)
    AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, bone), offset.x, offset.y, offset.z, rotation.x, rotation.y, rotation.z, true, true, false, true, 1, true)
    jobState.packageObject = obj
    SetModelAsNoLongerNeeded(propModel)
end

local function playAnimation(dict, anim, flag)
    if not dict or not anim then return end
    loadAnimDict(dict)
    TaskPlayAnim(PlayerPedId(), dict, anim, 8.0, -8.0, -1, flag or 49, 0.0, false, false, false)
end

local function rememberDeliveryVehicle()
    if not Config.VehicleRequirement.enabled then return end
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then
        local vehicle = GetVehiclePedIsIn(ped, false)
        local model = GetEntityModel(vehicle)
        for _, allowed in pairs(Config.VehicleRequirement.models) do
            if model == allowed then
                jobState.lastVehicle = vehicle
                break
            end
        end
    end
end

local function resetJob()
    jobState.active = false
    jobState.deliveriesAssigned = 0
    jobState.currentLocation = nil
    jobState.busy = false
    jobState.lastVehicle = nil
    clearWaypoint()
    removeDeliveryBlip()
    deletePackageProp()
end

local function ensureVehicle()
    if not Config.VehicleRequirement.enabled then
        return true
    end

    local ped = PlayerPedId()
    if Config.RequireOnFoot and IsPedInAnyVehicle(ped, false) then
        QBCore.Functions.Notify('Step out of the vehicle to make the drop.', 'error')
        return false
    end

    local vehicle
    if jobState.lastVehicle and DoesEntityExist(jobState.lastVehicle) then
        vehicle = jobState.lastVehicle
    elseif IsPedInAnyVehicle(ped, true) then
        vehicle = GetVehiclePedIsIn(ped, false)
    end

    if not vehicle or vehicle == 0 then
        local coords = GetEntityCoords(ped)
        vehicle = GetClosestVehicle(coords.x, coords.y, coords.z, Config.VehicleRequirement.searchRadius or 15.0, 0, 70)
    end

    if not vehicle or vehicle == 0 then
        QBCore.Functions.Notify(('Bring your %s closer to the address.'):format(Config.VehicleRequirement.label or 'delivery vehicle'), 'error')
        return false
    end

    local model = GetEntityModel(vehicle)
    for _, allowed in pairs(Config.VehicleRequirement.models) do
        if model == allowed then
            jobState.lastVehicle = vehicle
            return true
        end
    end

    QBCore.Functions.Notify('This vehicle is not registered for deliveries.', 'error')
    return false
end

local function handleDelivery(location)
    jobState.currentLocation = location
    setWaypoint(location.coords)
    setDeliveryBlip(location)
    rememberDeliveryVehicle()
    local label = location.label or 'Delivery'
    local current = location.sequence or jobState.deliveriesAssigned
    local total = location.total or Config.DeliveriesPerRun
    QBCore.Functions.Notify(('Delivery %s/%s: %s'):format(current, total, label), 'primary')
end

local function openSummaryMenu(data)
    local success, menuExport = pcall(function()
        return exports['qb-menu']
    end)
    if not success or not Config.UI.UseSummaryMenu then
        if data and data.totalPayout then
            QBCore.Functions.Notify(('Route complete! Earned %s%s'):format(Config.UI.Currency or '$', data.totalPayout), 'success')
        else
            QBCore.Functions.Notify('Route complete.', 'success')
        end
        return
    end

    local currency = Config.UI.Currency or '$'
    local menu = {
        {
            header = Config.UI.SummaryHeader or 'Courier Summary',
            isMenuHeader = true
        },
        {
            header = 'Total Payout',
            txt = currency .. (data.totalPayout or 0),
            isMenuHeader = false
        },
        {
            header = 'Deliveries Completed',
            txt = tostring(data.deliveries or 0),
            isMenuHeader = false
        }
    }

    if data.tips and data.tips > 0 then
        menu[#menu + 1] = {
            header = 'Tips Collected',
            txt = currency .. data.tips
        }
    end

    if data.perfectBonus and data.perfectBonus > 0 then
        menu[#menu + 1] = {
            header = 'Perfect Route Bonus',
            txt = currency .. data.perfectBonus
        }
    end

    if data.elapsed and data.elapsed > 0 then
        menu[#menu + 1] = {
            header = 'Route Time',
            txt = string.format('%s seconds', data.elapsed)
        }
    end

    if data.runsCompleted then
        menu[#menu + 1] = {
            header = 'Runs Completed',
            txt = tostring(data.runsCompleted)
        }
    end

    if data.bestTime and data.bestTime > 0 then
        menu[#menu + 1] = {
            header = 'Personal Best',
            txt = string.format('%s seconds', data.bestTime)
        }
    end

    menu[#menu + 1] = {
        header = 'Close',
        params = { event = 'qb-menu:client:closeMenu' }
    }

    menuExport:openMenu(menu)
end

local function finishRun(data)
    openSummaryMenu(data or {})
    resetJob()
end

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    spawnJobPed()
end)

RegisterNetEvent('qb-customcourier:client:AssignDelivery', function(location)
    jobState.active = true
    jobState.deliveriesAssigned = location.sequence or (jobState.deliveriesAssigned or 0) + 1
    handleDelivery(location)
end)

RegisterNetEvent('qb-customcourier:client:FinishJob', function(data)
    finishRun(data)
end)

RegisterNetEvent('qb-customcourier:client:CancelJob', function(reason)
    if reason then
        QBCore.Functions.Notify(reason, 'error')
    end
    resetJob()
end)

CreateThread(function()
    spawnJobPed()
end)

CreateThread(function()
    while true do
        if jobState.active and jobState.currentLocation then
            local sleep = 500
            local ped = PlayerPedId()
            local coords = GetEntityCoords(ped)
            local location = jobState.currentLocation.coords
            local distance = #(coords - location)

            if distance < Config.DeliveryRadius then
                sleep = 0
                DrawMarker(1, location.x, location.y, location.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 2.0, 2.0, 0.6, 200, 200, 50, 150, false, true, 2, false, nil, nil, false)

                if distance < Config.InteractionDistance then
                    QBCore.Functions.DrawText3D(location.x, location.y, location.z + 0.3, '~g~E~w~ - Deliver package')
                    if IsControlJustReleased(0, 38) and not jobState.busy then
                        if ensureVehicle() then
                            jobState.busy = true
                            attachPackageProp(ped)
                            local carry = Config.Animations.carry or {}
                            playAnimation(carry.dict, carry.anim, carry.flag)
                            QBCore.Functions.Progressbar('courier_delivery', 'Dropping off package...', Config.DeliveryTime, false, true, {
                                disableMovement = true,
                                disableCarMovement = true,
                                disableMouse = false,
                                disableCombat = true
                            }, {}, {}, {}, function()
                                local drop = Config.Animations.drop or {}
                                if drop.dict and drop.anim then
                                    loadAnimDict(drop.dict)
                                    TaskPlayAnim(ped, drop.dict, drop.anim, 8.0, -8.0, drop.duration or 1500, drop.flag or 48, 0.0, false, false, false)
                                    Wait(drop.duration or 1500)
                                end
                                ClearPedTasks(ped)
                                deletePackageProp()
                                TriggerServerEvent('qb-customcourier:server:CompleteDelivery')
                                jobState.busy = false
                            end, function()
                                ClearPedTasksImmediately(ped)
                                deletePackageProp()
                                jobState.busy = false
                                QBCore.Functions.Notify('Delivery cancelled.', 'error')
                            end)
                        end
                        Wait(500)
                    end
                end
            end

            Wait(sleep)
        else
            Wait(1000)
        end
    end
end)

RegisterCommand('courierstart', function()
    TriggerServerEvent('qb-customcourier:server:StartJob')
end)

RegisterCommand('courierstop', function()
    TriggerServerEvent('qb-customcourier:server:StopJob')
end)

RegisterCommand('courierstats', function()
    QBCore.Functions.TriggerCallback('qb-customcourier:server:GetStats', function(stats)
        if not stats then
            QBCore.Functions.Notify('No courier stats available yet.', 'error')
            return
        end
        local success, menuExport = pcall(function()
            return exports['qb-menu']
        end)
        if success and Config.UI.UseSummaryMenu then
            local currency = Config.UI.Currency or '$'
            local menu = {
                { header = 'Courier Career Stats', isMenuHeader = true },
                { header = 'Total Runs', txt = tostring(stats.runs or 0) },
                { header = 'Deliveries Made', txt = tostring(stats.deliveries or 0) },
                { header = 'Earnings', txt = currency .. tostring(stats.earned or 0) }
            }
            if stats.bestTime and stats.bestTime > 0 then
                menu[#menu + 1] = { header = 'Best Route Time', txt = string.format('%s seconds', stats.bestTime) }
            end
            menu[#menu + 1] = { header = 'Close', params = { event = 'qb-menu:client:closeMenu' } }
            menuExport:openMenu(menu)
        else
            QBCore.Functions.Notify(('Runs: %s | Deliveries: %s | Earnings: %s%s'):format(stats.runs or 0, stats.deliveries or 0, Config.UI.Currency or '$', stats.earned or 0), 'primary')
        end
    end, 'courier')
end)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    resetJob()
    if jobState.ped and DoesEntityExist(jobState.ped) then
        DeleteEntity(jobState.ped)
    end
    removeDeliveryBlip()
    deletePackageProp()
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if jobState.ped and DoesEntityExist(jobState.ped) then
        DeleteEntity(jobState.ped)
    end
    removeDeliveryBlip()
    deletePackageProp()
end)
