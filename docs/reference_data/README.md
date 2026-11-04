# Keeping the Market Prices current

The Market Prices screen shows what is in the `commodity_prices` collection in Firestore. This folder holds the spreadsheet that feeds it, and `tool/load_reference_data.py` checks the sheet and loads it. Nobody needs to open the Firebase console.

## The file

`commodity_prices.csv` opens in Excel or Google Sheets. One row per price.

| Column | What to put |
|---|---|
| `id` | A short name in lowercase letters, numbers and dashes, for example `maize`. It never changes, so a new price replaces the old one. |
| `commodity` | The name farmers see. |
| `category` | `grain`, `oilseed`, `cash_crop`, `legume`, `vegetable`, `fruit` or `livestock`. |
| `unit` | What the price is for: `per tonne`, `per kg`, `per 9 kg box`. Be exact. |
| `price_usd` | The price in US dollars. |
| `previous_price_usd` | The earlier price to compare with (last season, last month). Leave blank if there is none. |
| `as_of` | The date the price applies to, like `2026-11-04`. This is the date the price was announced or surveyed, not the day you typed it. The app shows it to farmers. |
| `basis` | What kind of price it is: "GMB producer price", "Average sale price", "Minimum farmgate price", "Typical trading range". |
| `source` | Who published it. |
| `source_url` | A link (https) where anyone can check it. |
| `status` | `ready` to load, `needs_check` to hold back, `todo` for an empty row waiting for a price. |
| `note` | Anything a farmer should know, such as "not an open-market price". |

**Rules the checker enforces:** every loaded price needs a source, a link, a basis and a date; the price must be above zero; the date cannot be in the future. A price older than about 13 months gives a warning.

## Updating

1. Edit the rows. Change `price_usd` and move the old price into `previous_price_usd`. Update `as_of`, `source` and `source_url`.
2. Check the file (nothing is written): `python tool/load_reference_data.py docs/reference_data/commodity_prices.csv`
3. If the list of "Would write" looks right, load it: `python tool/load_reference_data.py docs/reference_data/commodity_prices.csv --apply`

You must be signed in with `gcloud auth login` as an owner or editor of the Firebase project. The tool never deletes anything: to remove a price, delete its document in the console.

## Where to find prices

| Prices | Where | How often |
|---|---|---|
| Maize, traditional grains, soya, sunflower | Grain Marketing Board producer price announcements | Once a season |
| Wheat | Government and GMB winter wheat producer price | Once a season |
| Tobacco | Tobacco Industry and Marketing Board sales statistics | Weekly in season; season average after |
| Cotton | Agricultural Marketing Authority price announcement | Once a season |
| Vegetables, fruit | Agricultural Marketing Authority market reports; a survey at Mbare Musika | Weekly |
| Cattle, beef | Cold Storage Commission price notices | When announced |

## What was loaded on 4 November 2026

Ten prices were ready: maize, sorghum and traditional grains, soya beans, sunflower, winter wheat 2026, tobacco season average, and cotton grades A to D. They are official producer, minimum or average prices, **not today's open-market prices**, and the app says so under each price. Their dates run from May to September 2026.

Held back: tomatoes at Mbare (the only figure found is from a 14 September survey, so it is marked `needs_check`) and eight rows with no published price (beef cattle, broilers, eggs, onions, potatoes, cabbage, groundnuts, sugar beans). Fill these from the sources above before marking them `ready`.

## Before the first load

Deploy the app version that reads these fields first. An older app version reads prices under other field names and would show an empty or broken Market Prices screen once prices arrive.
