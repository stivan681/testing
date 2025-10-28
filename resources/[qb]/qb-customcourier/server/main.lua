local QBCore = exports['qb-core']:GetCoreObject()

local ActiveRuns = {}

local function notify(src, message, messageType)
    TriggerClientEvent('QBCore:Notify', src, message, messageType or 'primary')
end

local function awardPerfectBonus(src, Player, runData)
    if not Config.Bonus or (Config.Bonus.perfectRunBonus or 0) <= 0 then return 0 end
    if runData.deliveriesCompleted < Config.DeliveriesPerRun then return 0 end

    local bonus = Config.Bonus.perfectRunBonus
    Player.Functions.AddMoney(Config.Payment.account, bonus, 'qb-customcourier-perfect-run')
    runData.payout = runData.payout + bonus
    runData.perfectBonus = bonus
    notify(src, ('Perfect route bonus earned: $%s'):format(bonus), 'success')
    return bonus
end

local function getRandomLocation(previous)
    local choices = {}
    for index, location in ipairs(Config.DeliveryLocations) do
        if not previous or previous.label ~= location.label then
            choices[#choices + 1] = { idx = index, location = location }
        end
    end

    if #choices == 0 then
        return Config.DeliveryLocations[math.random(1, #Config.DeliveryLocations)]
    end

    local selected = choices[math.random(1, #choices)]
    return selected.location
end

local function finishRun(src)
    local runData = ActiveRuns[src]
    if not runData then return end

    local Player = QBCore.Functions.GetPlayer(src)
    ActiveRuns[src] = nil

    if Player and Config.Cooldown and Config.Cooldown > 0 then
        Player.Functions.SetMetaData('couriercooldown', os.time() + Config.Cooldown)
    end

    if not Player then
        TriggerClientEvent('qb-customcourier:client:FinishJob', src, {
            totalPayout = runData.payout,
            deliveries = runData.deliveriesCompleted
        })
        return
    end

    local elapsed = math.max(0, os.time() - (runData.startTime or os.time()))
    local stats = Player.PlayerData.metadata and Player.PlayerData.metadata.courierstats or {}
    stats.runs = (stats.runs or 0) + 1
    stats.deliveries = (stats.deliveries or 0) + runData.deliveriesCompleted

    awardPerfectBonus(src, Player, runData)

    stats.earned = (stats.earned or 0) + runData.payout
    if runData.deliveriesCompleted >= Config.DeliveriesPerRun then
        if not stats.bestTime or elapsed < stats.bestTime then
            stats.bestTime = elapsed
        end
    end
    Player.Functions.SetMetaData('courierstats', stats)

    TriggerClientEvent('qb-customcourier:client:FinishJob', src, {
        totalPayout = runData.payout,
        deliveries = runData.deliveriesCompleted,
        tips = runData.tips or 0,
        perfectBonus = runData.perfectBonus or 0,
        elapsed = elapsed,
        bestTime = stats.bestTime,
        runsCompleted = stats.runs
    })
end

local function assignNextDelivery(src)
    local runData = ActiveRuns[src]
    if not runData then return end

    if runData.deliveriesCompleted >= Config.DeliveriesPerRun then
        finishRun(src)
        return
    end

    local location = getRandomLocation(runData.lastLocation)
    runData.lastLocation = location
    TriggerClientEvent('qb-customcourier:client:AssignDelivery', src, {
        coords = location.coords,
        label = location.label,
        sequence = runData.deliveriesCompleted + 1,
        total = Config.DeliveriesPerRun
    })
end

local function stopRun(src, reason)
    if ActiveRuns[src] then
        ActiveRuns[src] = nil
        TriggerClientEvent('qb-customcourier:client:CancelJob', src, reason)
    end
end

RegisterNetEvent('qb-customcourier:server:StartJob', function()
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    if ActiveRuns[src] then
        notify(src, 'You already have an active delivery.', 'error')
        return
    end

    if Player.PlayerData.job.name ~= Config.JobName then
        notify(src, ('You must be employed as a %s.'):format(Config.JobLabel), 'error')
        return
    end

    if Config.RequiresDuty and not Player.PlayerData.job.onduty then
        notify(src, 'Clock in before starting your deliveries.', 'error')
        return
    end

    local lastRun = Player.PlayerData.metadata and Player.PlayerData.metadata.couriercooldown or 0
    if lastRun > os.time() then
        local remaining = lastRun - os.time()
        notify(src, ('You need to rest for %s seconds before taking another route.'):format(remaining), 'error')
        return
    end

    ActiveRuns[src] = {
        player = Player.PlayerData.citizenid,
        deliveriesCompleted = 0,
        payout = 0,
        lastLocation = nil,
        tips = 0,
        startTime = os.time(),
        perfectBonus = 0
    }

    notify(src, 'Route assigned, check your GPS for the first address.', 'success')
    assignNextDelivery(src)
end)

RegisterNetEvent('qb-customcourier:server:CompleteDelivery', function()
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local runData = ActiveRuns[src]
    if not runData then
        notify(src, 'You do not have any active deliveries.', 'error')
        return
    end

    runData.deliveriesCompleted = runData.deliveriesCompleted + 1

    local basePay = math.random(Config.Payment.min, Config.Payment.max)
    local bonus = Config.Payment.bonusPerDelivery * runData.deliveriesCompleted
    local payment = basePay + bonus

    runData.payout = runData.payout + payment

    Player.Functions.AddMoney(Config.Payment.account, payment, 'qb-customcourier-delivery')
    notify(src, ('Package delivered! Earned $%s.'):format(payment), 'success')

    if Config.Bonus and (Config.Bonus.tipChance or 0) > 0 then
        if math.random(100) <= Config.Bonus.tipChance then
            local tip = math.random(Config.Bonus.tipMin or 15, Config.Bonus.tipMax or 60)
            runData.tips = (runData.tips or 0) + tip
            runData.payout = runData.payout + tip
            Player.Functions.AddMoney(Config.Payment.account, tip, 'qb-customcourier-tip')
            notify(src, ('Customer left a tip! +$%s'):format(tip), 'success')
        end
    end

    assignNextDelivery(src)
end)

RegisterNetEvent('qb-customcourier:server:StopJob', function()
    local src = source
    stopRun(src, 'Route cancelled.')
end)

AddEventHandler('playerDropped', function()
    local src = source
    stopRun(src)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for src in pairs(ActiveRuns) do
        stopRun(src, 'Route cancelled.')
    end
end)

AddEventHandler('QBCore:Server:OnPlayerUnload', function(src)
    stopRun(src)
end)

QBCore.Functions.CreateCallback('qb-customcourier:server:GetStats', function(source, cb, jobName)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then
        cb(nil)
        return
    end
    if jobName and Player.PlayerData.job and Player.PlayerData.job.name ~= jobName then
        cb(nil)
        return
    end
    local stats = Player.PlayerData.metadata and Player.PlayerData.metadata.courierstats or {}
    cb({
        runs = stats.runs or 0,
        deliveries = stats.deliveries or 0,
        earned = stats.earned or 0,
        bestTime = stats.bestTime or 0
    })
end)
