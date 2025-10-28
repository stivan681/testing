# qb-customcourier

A standalone courier job designed for the [QB-Core](https://github.com/qbcore-framework) framework. The script provides a configurable delivery route that rewards players for completing multiple stops while optionally requiring the use of approved delivery vehicles.

## Features

- 📦 Configurable delivery locations, payouts, and per-run limits.
- 🚚 Optional vehicle restrictions to keep players in branded vans (with nearby vehicle validation).
- 🕒 Built-in cooldown metadata and personal best tracking to encourage pacing.
- 🎯 qb-target integration with an automatic fallback interaction marker.
- 🎁 Immersive delivery flow with box-carry animations, custom props, and route blips.
- 💰 Dynamic tip system and perfect-run bonuses for clean routes.
- 📊 Finish-line summary UI plus `/courierstats` for long-term progress.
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
- Vehicle restrictions accept model names (automatically hashed) or pre-hashed values.
- Fine-tune immersion with `Config.PackageProp`, `Config.Animations`, and `Config.RouteBlip`.
- Adjust UI preferences with `Config.UI` or tweak bonus payouts under `Config.Bonus`.

## Usage

- Clock in as a courier and interact with the start ped (or use `/courierstart`).
- The assigned route will create a GPS waypoint and blip for each address.
- Exit your van, grab the parcel, and complete the delivery animation to earn cash.
- Collect random tips along the way and aim for a perfect route bonus.
- Use `/courierstop` to abandon an active route, or `/courierstats` to review your record.

## Notes

- The script stores a simple cooldown timer inside `PlayerData.metadata.couriercooldown`; integrate with your character saving system if you want persistence across restarts.
- Progress bars rely on the default QB-Core progressbar export.
