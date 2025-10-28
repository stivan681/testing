Config = {}

Config.JobName = 'courier'
Config.JobLabel = 'Courier'
Config.RequiresDuty = true
Config.DeliveriesPerRun = 4
Config.Cooldown = 120 -- seconds between runs
Config.DeliveryRadius = 20.0
Config.InteractionDistance = 2.5
Config.DeliveryTime = 5500 -- milliseconds used for the progress bar
Config.RequireOnFoot = true

Config.Payment = {
    min = 180,
    max = 260,
    account = 'cash',
    bonusPerDelivery = 35
}

Config.JobPed = {
    model = 's_m_m_postal_02',
    coords = vector4(-422.84, -2789.48, 6.0, 90.0)
}

Config.VehicleRequirement = {
    enabled = true,
    models = {
        joaat('boxville2'),
        joaat('pony'),
        joaat('mule3')
    },
    label = 'delivery van',
    searchRadius = 18.0
}

Config.UseTarget = true
Config.TargetIcon = 'fa-solid fa-box'
Config.TargetLabel = 'Start courier route'
Config.TargetDistance = 2.5

Config.RouteBlip = {
    enabled = true,
    sprite = 478,
    color = 5,
    scale = 1.0
}

Config.PackageProp = {
    model = 'hei_prop_heist_box',
    bone = 60309,
    offset = vector3(0.05, 0.12, -0.22),
    rotation = vector3(-5.0, 300.0, 85.0)
}

Config.Animations = {
    carry = {
        dict = 'anim@heists@box_carry@',
        anim = 'idle',
        flag = 49
    },
    drop = {
        dict = 'anim@heists@narcotics@trash',
        anim = 'drop_off',
        duration = 2000,
        flag = 48
    }
}

Config.UI = {
    UseSummaryMenu = true,
    SummaryHeader = 'Courier Route Summary',
    Currency = '$'
}

Config.Bonus = {
    tipChance = 22,
    tipMin = 35,
    tipMax = 110,
    perfectRunBonus = 200
}

Config.DeliveryLocations = {
    { coords = vector3(-42.17, -1749.54, 29.43), label = 'Strawberry Convenience' },
    { coords = vector3(114.47, -1961.1, 21.33), label = 'Forum Drive Apartments' },
    { coords = vector3(303.05, -2004.52, 20.16), label = 'Davis Motels' },
    { coords = vector3(-154.65, -942.3, 29.28), label = 'Integrity Way Offices' },
    { coords = vector3(-630.74, -223.88, 38.06), label = 'Weazel Plaza' },
    { coords = vector3(356.25, -594.57, 28.78), label = 'Pillbox Hill' },
    { coords = vector3(848.64, -900.72, 25.25), label = 'Mirror Park Blvd' },
    { coords = vector3(1136.14, -666.73, 57.82), label = 'El Rancho Blvd' }
}
