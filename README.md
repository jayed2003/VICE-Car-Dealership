# VICE Car Dealership

![VICE Car Dealership](images/thumbnail.jpg)

Buy the Status Auto Imports showroom in Vice City and run it yourself. Stock it with cars, dress for work, clock in and sell to the customers who walk through the door.

A script mod for GTA VI story mode, version **1.0.2.1**. It runs on [VISE](https://github.com/letilav0/VISE) by letilav0. It is not an official VISE mod.

## What you can do

- **Own the showroom.** Buy it for $60,000 with an app on your phone or at the For Sale sign outside.
- **Stock it.** Choose from 141 cars by category, or search by name. Give each one a spot on the floor and a price.
- **Sell face to face.** Customers walk in, look around and ask for you. Talk the car up, ask for your price or make a deal.
- **Build a rating.** Quick service and fair prices bring more customers.
- **Bring in shipments.** Order up to six cars and drive the truck in from the docks or the airport.
- **Work with your partner.** Jason or Lucia can sell beside you, run the place while you are away, or fetch a shipment.
- **Sell stolen cars.** Bring them to the drop-off and sell them as they are, or repair them first.

All money goes through your bank account.

## What you need

| Runner | VISE version | Played? |
|---|---|---|
| Larp More Better | 1.2.2 or newer | Yes, on 0.9.1 with VISE 1.2.2 |
| Vodka | 1.2.6 or newer | By players, see [Changes](#changes) |
| Tequila | 1.2.2 or newer | Not yet |
| Tequila, Native version | 1.2.5 or newer | Not yet |

On Vodka, older VISE versions can crash or hang by themselves. On Tequila's Native version, they cannot run script mods. The switch in Tequila's launcher may still install 1.2.2, so get VISE from [its releases page](https://github.com/letilav0/VISE/releases).

It works with Jason and Lucia as they are. You need no other mods.

## Install

1. Close the game.
2. Download `VICE-Car-Dealership.zip` from the [latest release](https://github.com/jayed2003/VICE-Car-Dealership/releases/latest) and unpack it.
3. Open the folder that has `vise_core.dll` in it. That is normally the folder with `larp.exe`, `vodka.exe` or `tequila.exe`.
4. Copy the `scripts` folder into it. Say yes if Windows asks to merge folders.
5. Tequila's Native version only: do step 4 again in the `native` folder next to `tequila.exe`.
6. Start the game.

**Updating from an older version:** do the same and let Windows replace the files. Your showroom and your cars stay.

On Vodka, turn VISE on under **Mods > VISE**. The "Native mods" switch is for other mods.

## How to play

1. Buy the showroom with the **Vice City Commercial** app on your phone, or at the For Sale sign. Your bank account must be able to hold $60,000. The first account level stops at $15,000.
2. Take the upstairs door to your office and put on the dealership outfit at the wardrobe.
3. Use the computer to buy cars, give them spots and prices, and clock in.
4. Go downstairs and talk to your customers.
5. Clock out at the computer when you are done. The showroom's own cars come back, and you can switch character again.

You can only sell while you are clocked in and wearing the outfit.

### Your partner

Hold right click (LT on a controller) near them:

| Key | What they do |
|---|---|
| `1` | Run the showroom, also while you are away |
| `2` | Go home |
| `3` | Fetch the shipment you ordered |

### Stolen cars

Clock in, then steal a car the showroom can sell. While you drive it, a garage icon on the map shows where to bring it. Police, service and military vehicles and motorcycles are not accepted.

## Good to know

- All your save games share one showroom. It is kept in `scripts\.data\car_showroom.json`.
- Car mods are fine. The computer shows pictures of the original cars.
- If the game will not load the dealership outfit for you, the mod says so and lets you clock in as you are.
- Do not use it together with another mod that changes the Status Auto showroom.

## If something goes wrong

Open an issue. Say which runner and which VISE version you use, what you did and what happened, and attach `vise.log` from the folder with `vise_core.dll`.

## Changes

- **1.0.2** Fixes another likely cause of the crash when you leave the showroom while clocked in, reported on Vodka. The mod no longer hides the showroom's own cars under the ground. It takes them away and puts the same models back after you clock out. Cars on the parking lot outside are no longer touched.
- **1.0.1** Fixes a likely cause of crashes when the showroom loads or when you leave it, reported on Vodka. The mod no longer touches cars that the game has already removed, and it moves the showroom's cars one at a time.
- **1.0** First release.

## Remove

Clock out and close the game. Then delete:

- `scripts\car_showroom.luau`
- the folder `scripts\car_showroom`
- `scripts\lib\car_showroom_*.luau`

Your showroom stays saved in case you install the mod again. To start over, delete `scripts\.data\car_showroom.json` too.

## Credits

- [VISE](https://github.com/letilav0/VISE) by letilav0 (MIT License) runs the mod. The car categories are based on its vehicle catalogue.
- Grand Theft Auto VI belongs to Rockstar Games. This is an unofficial fan project for offline story mode.

## License

You may change the mod, publish your own changed version and use parts of it in your work, with credit and a link to this page. **Please do not repost it unchanged on other sites.** Share a link instead. The full terms are in [LICENSE](LICENSE).
