# qb-customcourier

A standalone courier job designed for the [QB-Core](https://github.com/qbcore-framework) framework. The script provides a configurable delivery route that rewards players for completing multiple stops while optionally requiring the use of approved delivery vehicles.

## Features

- 📦 Configurable delivery locations, payouts, and per-run limits.
- 🚚 Optional vehicle restrictions to keep players in branded vans.
- 🕒 Built-in cooldown metadata to prevent spam runs.
- 🎯 qb-target integration with an automatic fallback interaction marker.
- 🛠️ Simple configuration file for quick tweaks.

## Installation

1. Copy the `qb-customcourier` folder into your server's `resources/[qb]` directory.
2. Ensure the resource in your `server.cfg` after `qb-core`:
   ```cfg
   ensure qb-core
   ensure qb-customcourier
   ```
3. Add the `courier` job to your `qb-core/shared/jobs.lua` (example):
   ```lua
   ['courier'] = {
       label = 'Courier',
       defaultDuty = true,
       offDutyPay = false,
       grades = {
           ['0'] = {
               name = 'Driver',
               payment = 80
           },
       }
   },
   ```
4. (Optional) Add a vehicle to your shared vehicles file for employees.

## Configuration Highlights

- Edit `config.lua` to change delivery coordinates, payouts, cooldowns, or the start ped.
- Toggle `Config.VehicleRequirement.enabled` to allow any vehicle.
- Adjust `Config.DeliveriesPerRun` for longer or shorter routes.
- Vehicle restrictions accept hashes (use `joaat('modelname')`).

## Usage

- Clock in as a courier and interact with the start ped (or use `/courierstart`).
- Follow the GPS waypoint to each drop-off.
- Use `/courierstop` to abandon an active route.

## Notes

- The script stores a simple cooldown timer inside `PlayerData.metadata.couriercooldown`; integrate with your character saving system if you want persistence across restarts.
- Progress bars rely on the default QB-Core progressbar export.
