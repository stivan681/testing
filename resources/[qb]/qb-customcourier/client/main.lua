local QBCore = exports['qb-core']:GetCoreObject()

local jobState = {
    active = false,
    deliveriesAssigned = 0,
    currentLocation = nil,
    ped = nil
}

local function loadModel(model)
    if type(model) == 'string' then model = joaat(model) end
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

local function resetJob()
    jobState.active = false
    jobState.deliveriesAssigned = 0
    jobState.currentLocation = nil
    clearWaypoint()
end

local function ensureVehicle()
    if not Config.VehicleRequirement.enabled then
        return true
    end

    local ped = PlayerPedId()
    if not IsPedInAnyVehicle(ped, false) then
        QBCore.Functions.Notify('You need to be in your delivery van.', 'error')
        return false
    end

    local vehicle = GetVehiclePedIsIn(ped, false)
    local model = GetEntityModel(vehicle)
    for _, allowed in pairs(Config.VehicleRequirement.models) do
        if model == allowed then
            return true
        end
    end

    QBCore.Functions.Notify('This vehicle is not registered for deliveries.', 'error')
    return false
end

local function handleDelivery(location)
    jobState.currentLocation = location
    setWaypoint(location.coords)
    local label = location.label or 'Delivery'
    QBCore.Functions.Notify(('Delivery %s/%s: %s'):format(jobState.deliveriesAssigned, Config.DeliveriesPerRun, label), 'primary')
end

local function finishRun(data)
    if data and data.totalPayout then
        QBCore.Functions.Notify(('Route complete! Earned $%s'):format(data.totalPayout), 'success')
    else
        QBCore.Functions.Notify('Route complete.', 'success')
    end
    resetJob()
end

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    spawnJobPed()
end)

RegisterNetEvent('qb-customcourier:client:AssignDelivery', function(location)
    jobState.active = true
    jobState.deliveriesAssigned = (jobState.deliveriesAssigned or 0) + 1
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
                    if IsControlJustReleased(0, 38) then
                        if ensureVehicle() then
                            TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_CLIPBOARD', 0, true)
                            QBCore.Functions.Progressbar('courier_delivery', 'Dropping off package...', Config.DeliveryTime, false, true, {
                                disableMovement = false,
                                disableCarMovement = false,
                                disableMouse = false,
                                disableCombat = true
                            }, {}, {}, {}, function()
                                ClearPedTasks(ped)
                                TriggerServerEvent('qb-customcourier:server:CompleteDelivery')
                            end, function()
                                ClearPedTasksImmediately(ped)
                                QBCore.Functions.Notify('Delivery cancelled.', 'error')
                            end)
                        end
                        Wait(1500)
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

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    resetJob()
    if jobState.ped and DoesEntityExist(jobState.ped) then
        DeleteEntity(jobState.ped)
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if jobState.ped and DoesEntityExist(jobState.ped) then
        DeleteEntity(jobState.ped)
    end
end)
