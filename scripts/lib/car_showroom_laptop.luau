-- The office computer of car_showroom.luau: a desktop with four apps, as one full-screen page.
-- Called with what the apps need from the mod; returns the page.

local Cars = require("car_showroom_cars")
local Deal = require("car_showroom_deal")
local Draw = require("ui_kit_draw")
local Input = require("ui_kit_input")
local Look = require("ui_kit_look")
local Parts = require("ui_kit_parts")
local UI = require("ui_kit")

local money = Deal.money

-- Keys ------------------------------------------------------------------------------------------
-- The kit draws Xbox buttons whatever you play with. While you use the keyboard, draw the key instead.

local KEYS = { btn_a = "Enter", btn_b = "Bksp", btn_x = "Space", btn_y = "F", btn_lb = "Q", btn_rb = "E" }
local draw_icon, button_size = Draw.icon, Draw.button_size

local function key_for(name)
    return Input.device() == "keyboard" and KEYS[name] or nil
end

function Draw.button_size(name, h)
    local key = key_for(name)
    if key == nil then
        return button_size(name, h)
    end
    return math.max(h, Draw.measure(key, Draw.cap_size(h * 0.45, "heavy"), "heavy") + h * 0.6), h
end

function Draw.icon(name, x, y, w, h, c, part)
    local key = key_for(name)
    if key == nil then
        return draw_icon(name, x, y, w, h, c, part)
    end
    local cap = h * 0.45
    Draw.rect(x, y, w, h, c or { 249, 249, 249, 1 })
    Draw.text(key, x + w / 2, y + (h - cap) / 2, { size = Draw.cap_size(cap, "heavy"), face = "heavy",
        color = { 28, 28, 33, 1 }, align = "center", capline = true })
    return true
end

-- The dark edge round button words is four more copies of them. The kit stops drawing after 360 pieces
-- a frame, and a full list needs those.
local draw_text = Draw.text
function Draw.text(text, x, y, o)
    if o ~= nil and o.color == Look.colors.outline then
        return 0, 0
    end
    return draw_text(text, x, y, o)
end

-- W A S D reach the game as a controller's stick: read them as keys first.
for action, keys in pairs({ up = { "UP", "W" }, down = { "DOWN", "S" }, left = { "LEFT", "A" }, right = { "RIGHT", "D" } }) do
    Input.bind(action, keys)
end

-- Photos ----------------------------------------------------------------------------------------
-- The game's own photo of each car, 2 by 1: always the original car, also when a mod replaced it. These are filed
-- under another name than the car's.

local PHOTO = {
    comet7 = "0xA994EC7E1DCB1CEC", -- vise-validate: ignore
    italirsx = "0xA491A453BC5E0D15", -- vise-validate: ignore
    wymankitcar = "0xCEE835474B3FE2DC", -- vise-validate: ignore
    cometretro = "0xB2169B2A71F6D359", -- vise-validate: ignore
    gauntlet5 = "0x9A76702C6ECB1BE5", -- vise-validate: ignore
    tulip2 = "0xC66B22908D366F2C", -- vise-validate: ignore
    baller8 = "0x85D9EC78F449610E", -- vise-validate: ignore
}
local KIND = {} -- by model
for _, kind in ipairs(Cars.kinds) do
    for model in string.gmatch(kind[2], "%S+") do
        KIND[model] = kind[1]
    end
end
local held = nil -- the photo the game keeps loaded for us: one at a time

local function drop_photo()
    if held ~= nil then
        vise.gameui.texture_set_release(held)
        held = nil
    end
end

return function(mod)
    local S, CAR = mod.S, mod.CAR
    local page
    local fill
    local kind = nil -- the kind of car you look at: nil is the list of kinds
    local query, typing = "", nil -- what you search for; the kit's text box, while it is open
    local stock, every -- the models this game has: the dealers' by year, and all cars by make. Asked once

    -- Beside the photo. The row has the name and the price already: twice is more than the game can draw.
    local function worth_of(info)
        return { title = "Worth " .. money(info.market), body = "" }
    end

    -- The cars of a list with every word you typed in their name, or those of the kind you look at.
    local function matches(list)
        local found = {}
        for _, model in ipairs(list) do
            local name, all = string.lower(CAR[model].name), query ~= "" or typing ~= nil or KIND[model] == kind
            for word in string.gmatch(string.lower(query), "%S+") do
                all = all and string.find(name, word, 1, true) ~= nil
            end
            if all then
                table.insert(found, model)
            end
        end
        return found
    end

    local function found_header(found)
        return UI.header(if query == "" then "All cars" elseif #found == 0 then "No car has that name" else #found .. " found")
    end

    local function refill()
        local list = page:list()
        if list ~= nil then -- the home screen has none
            list.selected, list.first = 0, 1 -- the first car found
        end
        fill()
    end

    -- The kinds of car there are in a list. Each shows its first car, and what one costs.
    local function kind_rows(rows, list, price)
        for _, k in ipairs(Cars.kinds) do
            local n, first, low, high = 0, nil, math.huge, 0
            for _, model in ipairs(list) do
                if KIND[model] == k[1] then
                    n += 1
                    first = first or model
                    low, high = math.min(low, price(model)), math.max(high, price(model))
                end
            end
            if n > 0 then
                table.insert(rows, UI.action(k[1], function()
                    kind = k[1]
                    refill()
                end, { id = "kind " .. k[1], badge = n .. (if n == 1 then " car" else " cars"), model = first, hint = "Open",
                    detail = { title = if n == 1 then money(low) else money(low) .. " to " .. money(high), body = "" } }))
            end
        end
        return rows
    end

    -- Car Market ---------------------------------------------------------------------------------

    local function buy(info)
        if #S.cars >= mod.max_cars then
            return mod.say("Car Market", "You own " .. mod.max_cars .. " cars already. Sell some first.")
        end
        UI.confirm("Buy the " .. info.name .. "?", money(info.cost) .. " from your bank. Its market value is "
            .. money(info.market) .. ".", function(yes)
            if yes and mod.pay(info.cost) then
                table.insert(S.cars, { m = info.model, c = info.cost, p = info.market })
                mod.save()
                mod.say("Car Market", info.name .. " bought. Give it a place in Floor Manager.")
                fill()
            end
        end, { options = { "Buy", "Not now" } })
    end

    local function market_rows()
        if stock == nil then
            stock = {}
            for _, c in ipairs(mod.CARS) do
                if mod.exists(c[1]) then
                    table.insert(stock, c[1])
                end
            end
        end
        if kind == nil and query == "" and typing == nil then
            return kind_rows({ UI.header("For dealers only") }, stock, function(model) return CAR[model].cost end)
        end
        local found = matches(stock)
        local rows = { if query == "" and typing == nil then UI.header(kind) else found_header(found) }
        for _, model in ipairs(found) do
            local info = CAR[model]
            table.insert(rows, UI.action(info.name, function() buy(info) end, { id = info.model, badge = money(info.cost),
                detail = worth_of(info),
                model = info.model, hint = "Buy" }))
        end
        return rows
    end

    -- Floor Manager ------------------------------------------------------------------------------

    local function send_back(car)
        table.remove(S.cars, table.find(S.cars, car))
        mod.refund(if car.hot then 0 else car.c)
        mod.save()
        fill()
    end

    local function interest(car)
        return string.format("%d%%",
            Deal.interest(car.p, mod.worth(car), Deal.rating(S.stars)) * 100 + 0.5)
    end

    local function about(car)
        return "Your price " .. money(car.p) .. "\nMarket value " .. money(mod.worth(car))
            .. (if car.k then " (damaged, " .. car.k .. "%)" else "") .. "\nWanted by " .. interest(car)
    end

    -- Every empty spot; fn(its number) when you pick one.
    local function spot_list(title, fn)
        local rows = {}
        local menu
        for i, spot in ipairs(mod.spots) do
            if mod.on_spot(i) == nil then
                table.insert(rows, UI.action(spot.name, function()
                    menu:close()
                    fn(i)
                end))
            end
        end
        if #rows == 0 then
            rows = { UI.info("Every spot is taken.") }
        end
        menu = UI.menu(title, rows)
        menu:open()
    end

    -- What you can do with a car of yours, on the floor or in storage.
    local function car_menu(car)
        local menu
        local market = mod.worth(car)
        local step = math.max(100, Deal.hundreds(market * 0.01))
        local function finish()
            menu:close() -- saves too
        end
        -- The menu shows copies of the rows it was given: change those.
        local function set_price(n)
            car.p = n
            local bar = menu:get("price")
            bar.min, bar.max = math.min(bar.min, n), math.max(bar.max, n)
            bar.value, bar.format = n, money(n)
            menu:get("wanted").text = interest(car)
            local row = page:list():current()
            if row ~= nil and row.detail ~= nil then
                row.detail.body = about(car)
            end
        end
        local function type_price()
            local box = UI.keyboard({ title = "Type your price, then Enter", max = 8, numeric = true,
                on_done = function(text)
                    local n = tonumber(text)
                    if n ~= nil and n >= 100 then
                        set_price(n)
                    else
                        mod.say("Floor Manager", "Type a price of $100 or more.")
                    end
                end })
            -- its own hints are for a controller: on a keyboard Enter is done, and Backspace deletes
            local draw = box.draw
            function box.draw(self, on_top)
                local keys = Input.device() == "keyboard"
                draw(self, on_top and not keys)
                if on_top and keys then
                    Parts.hints({ { "accept", "Done" }, { "back", "Delete" } })
                end
            end
            box:open()
        end
        local rows = {
            UI.slider("Price  < >", { id = "price", min = math.min(car.p, market - 50 * step),
                max = math.max(car.p, market + 100 * step), step = step, value = car.p, format = money(car.p) }, set_price),
            UI.action("Type a price", type_price),
            UI.info("Customers who want it", interest(car), { id = "wanted" }),
            UI.info("Market value", money(market)), UI.info(if car.hot then "Repairs" else "You paid", money(car.c)),
            UI.action(if car.spot then "Move to another spot" else "Put it on a spot", function()
                spot_list("Pick a spot", function(i)
                    car.spot = i
                    finish()
                end)
            end) }
        if car.spot ~= nil then
            table.insert(rows, UI.action("Move it to storage", function()
                car.spot = nil
                finish()
            end))
        end
        table.insert(rows, UI.action(if car.hot then "Get rid of it" else "Send it back", function()
            menu:close()
            send_back(car)
        end, { badge = if car.hot then nil else money(car.c) }))
        menu = UI.menu(CAR[car.m].name, rows, { on_close = function()
            mod.save()
            fill()
        end })
        local draw = menu.draw
        function menu.draw(self, on_top)
            if on_top then -- not behind the price box or the list of spots
                draw(self, on_top)
            end
        end
        menu:open()
    end

    -- An empty spot: the cars in storage to put there.
    local function fill_spot(i)
        local rows = {}
        local menu
        for _, car in ipairs(S.cars) do
            if car.spot == nil then
                table.insert(rows, UI.action(CAR[car.m].name, function()
                    car.spot = i
                    mod.save()
                    menu:close()
                    fill()
                end, { badge = money(car.p) }))
            end
        end
        if #rows == 0 then
            rows = { UI.info("No cars in storage. Buy one in Car Market.") }
        end
        menu = UI.menu(mod.spots[i].name, rows)
        menu:open()
    end

    local function floor_rows()
        local rows = { UI.header("Display spots") }
        for i, spot in ipairs(mod.spots) do
            local car = mod.on_spot(i)
            table.insert(rows, if car ~= nil
                then UI.action(spot.name, function() car_menu(car) end, { id = "spot" .. i,
                    badge = string.match(CAR[car.m].name, " (.+)"), -- without the make: see Draw.text above
                    detail = { title = string.match(CAR[car.m].name, " (.+)"), body = about(car) }, model = car.m, hint = "Manage" })
                else UI.action(spot.name, function() fill_spot(i) end, { id = "spot" .. i, badge = "Empty",
                    desc = "Pick a car from storage for this spot.", hint = "Place a car" }))
        end
        table.insert(rows, UI.header("In storage"))
        local none = true
        for n, car in ipairs(S.cars) do
            if car.spot == nil then
                none = false
                table.insert(rows, UI.action(CAR[car.m].name, function() car_menu(car) end, { id = "stored" .. n,
                    badge = money(car.p), detail = { title = string.match(CAR[car.m].name, " (.+)"), body = about(car) }, model = car.m, hint = "Manage" }))
            end
        end
        if none then
            table.insert(rows, UI.info("Nothing"))
        end
        return rows
    end

    -- Dealer Desk --------------------------------------------------------------------------------

    local function desk_rows()
        local rating = Deal.rating(S.stars)
        local rows = {
            UI.action(if mod.on_shift() then "Clock out" else "Clock in", function()
                page:close()
                mod.clock()
            end, { id = "clock", hint = if mod.on_shift() then "Clock out" else "Clock in", desc = "You need the dealership outfit from the wardrobe to clock in." }),
            UI.header("Business"),
            UI.info("Rating", string.format("%.1f of 5 stars", rating)),
            UI.action("How ratings work", nil, { id = "ratings", detail = { title = "Ratings", body =
                "Your last 20 customers, averaged. More stars: more customers, who pay more.\n"
                .. "Fewer stars: a long wait, a price far over market, a lost sale." } }),
            UI.info("Cars sold", tostring(S.sold)),
            UI.info("Income from sales", money(S.takings)),
            UI.info("Profit", money(S.profit)),
        }
        if S.owed > 0 then
            table.insert(rows, UI.info("Waiting for room in your bank", money(S.owed)))
        end
        table.insert(rows, UI.header("Latest sales"))
        for i = 1, math.min(5, #S.sales) do -- more would not fit in what the kit can draw
            local s = string.split(S.sales[i], "|")
            table.insert(rows, UI.info(string.match(s[1], " (.+)") or s[1], s[2] .. "  " .. s[3] .. "  " .. s[4] .. "/5"))
        end
        if #S.sales == 0 then
            table.insert(rows, UI.info("None yet"))
        end
        return rows
    end

    -- Shipments ----------------------------------------------------------------------------------

    local ship = mod.shipment
    local picked = {} -- the models you want on the truck

    local function ship_row(model, id, hint, fn)
        local info = CAR[model]
        return UI.action(info.name, fn, { id = id, badge = money(ship.price(model)), model = model, hint = hint,
            detail = worth_of(info) })
    end

    local function waiting_rows(at, cars)
        local rows = { UI.header("Your shipment"), UI.info("Where", at) }
        for _, model in ipairs(cars) do
            table.insert(rows, UI.info(CAR[model].name, money(ship.price(model))))
        end
        if not ship.away() then
            table.insert(rows, UI.action("Set the GPS to it", ship.guide, { id = "gps", hint = "Set GPS" }))
            table.insert(rows, UI.action("Cancel the shipment", function()
                UI.confirm("Cancel the shipment?", "You get " .. money(ship.total(cars)) .. " back.", function(yes)
                    if yes then
                        ship.cancel()
                        fill()
                    end
                end, { options = { "Cancel it", "Keep it" } })
            end, { id = "cancel", hint = "Cancel" }))
        end
        return rows
    end

    local function order()
        local total = money(ship.total(picked))
        UI.confirm("Order this shipment?", #picked .. (if #picked == 1 then " car" else " cars") .. " for " .. total
            .. " from your bank.\nThe truck arrives at the docks or the airport.", function(yes)
                if yes and ship.order(picked) then
                    picked = {}
                    fill()
                end
            end, { options = { "Order", "Not yet" } })
    end

    local function ship_rows()
        local at, cars = ship.state()
        if at ~= nil then
            return waiting_rows(at, cars)
        end
        if every == nil then
            every = {}
            for _, list in ipairs(mod.ALL) do
                for _, c in ipairs(list) do
                    if mod.exists(c[1]) then
                        table.insert(every, c[1])
                    end
                end
            end
            local function by(model)
                return string.gsub(CAR[model].name, "^'%d+ ", "") .. model -- not by the year before the make
            end
            table.sort(every, function(a, b) return by(a) < by(b) end)
        end
        local found = matches(every)
        local function add(rows)
            for _, model in ipairs(found) do
                table.insert(rows, ship_row(model, model, "Add", function()
                    local list = table.clone(picked)
                    table.insert(list, model)
                    local why = ship.refusal(list)
                    if why ~= nil then
                        return mod.say("Shipments", why)
                    end
                    picked = list
                    if kind ~= nil and query == "" then -- the next one may be of the same kind
                        return fill()
                    end
                    if query ~= "" then -- found and added: back to the whole page, on Order
                        query = ""
                        fill()
                        return page:list():select("order")
                    end
                    fill()
                end))
            end
            return rows
        end
        if query ~= "" or typing ~= nil then
            return add({ found_header(found) })
        elseif kind ~= nil then
            return add({ UI.header(kind .. ": " .. #picked .. " of 6 on the truck") })
        end
        local rows = { UI.header("On the truck: " .. #picked .. " of 6") }
        for i, model in ipairs(picked) do
            table.insert(rows, ship_row(model, "on" .. i, "Remove", function()
                table.remove(picked, i)
                fill()
            end))
        end
        table.insert(rows, if #picked == 0 then UI.info("Pick cars from the list")
            else UI.action("Order the shipment", order, { id = "order", badge = money(ship.total(picked)), hint = "Order",
                desc = "You have to be clocked in to order." }))
        table.insert(rows, UI.header("Add a car"))
        return kind_rows(rows, every, ship.price)
    end

    -- The desktop --------------------------------------------------------------------------------

    local function icon(label, image, tab)
        return { label = label, image = "car_showroom/" .. image .. ".png", on_select = function() page:set_tab(tab) end }
    end
    page = UI.page({
        title = mod.name, bar = "top",
        tabs = {
            -- short names: they are drawn letter by letter on every page, see Draw.text above
            { name = "Home", cards = { icon("Car Market", "market", 2), icon("Floor Manager", "floor", 3),
                icon("Dealer Desk", "desk", 4), icon("Shipments", "ship", 5) } },
            { name = "Market", rows = {} },
            { name = "Floor", rows = {} },
            { name = "Desk", rows = {} },
            { name = "Orders", rows = {} },
        },
        on_open = function()
            query, typing, kind = "", nil, nil
            page:set_tab(1)
            fill()
        end,
        on_close = function()
            drop_photo()
            mod.stand_up()
        end,
    })

    local function draw_photo(model, x, y, w)
        local key = PHOTO[model] or vise.mm3_64("grid_sml_l_veh_" .. model)
        if key ~= held then
            drop_photo()
            held = key
        end
        local h = w / 2
        Draw.rect(x, y, w, h, { 0, 0, 0, 0.3 }) -- while it loads
        if vise.gameui.texture_set(key) then
            local W, H = Draw.width(), Draw.height()
            mod.nat("GRAPHICS::_DRAW_SPRITE_WITH_UV", "u64,u64,f32,f32,f32,f32,f32,i32,i32,i32,i32,f32,f32,f32,f32->",
                key, key, (x + w / 2) / W, (y + h / 2) / H, w / W, h / H, 0, 255, 255, 255, 255, 0, 0, 1, 1)
        end
    end

    -- Search -------------------------------------------------------------------------------------
    -- A bar above the two long lists. On a keyboard the list follows what you type; a controller gets the kit's keys.

    local function searchable()
        return page.tab == 2 or (page.tab == 5 and ship.state() == nil)
    end

    -- Back from a kind of car or from what you searched for, to the whole page.
    local function leave_kind()
        local row = kind and "kind " .. kind
        query, kind = "", nil
        refill()
        if row ~= nil then
            page:list():select(row)
        end
    end

    -- The runners turn many letters into controller buttons (P is Pause, T is up): while you type, those stay quiet.
    -- pause, its second one, map, select, save clip
    local LETTERS = { 0xD82E0BD2, 0x4A903C11, 0xE31C6A41, 0x171910DC, 0x5B3AF9E3 }

    local function search()
        local keys = Input.device() == "keyboard"
        local function done()
            typing = nil
            refill()
        end
        query, kind = "", nil
        typing = UI.keyboard({ title = "Search for a car", max = 20, on_done = done, on_cancel = done })
        local update, draw = typing.update, typing.draw
        function typing.update(self, dt)
            if keys then
                Input.set_device("keyboard")
                for _, control in ipairs(LETTERS) do
                    mod.nat("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, control, false)
                end
            end
            local open = update(self, dt)
            if open and query ~= self.value then
                query = self.value
                refill()
            elseif open and keys and self.quiet <= 0 and Input.pressed("down") then
                done()
                return false
            end
            return open
        end
        function typing.draw(self, on_top)
            if not keys then
                draw(self, on_top)
            elseif on_top then
                Parts.hints({ { "accept", "Done" }, { "back", "Delete" } })
            end
        end
        typing:open()
        refill()
    end

    local update_page = page.update
    function page.update(self, dt)
        if searchable() and Input.pressed("extra") then
            search()
            return true
        elseif searchable() and (kind ~= nil or query ~= "") and Input.pressed("back") then
            leave_kind()
            return true
        end
        local tab = self.tab
        local open = update_page(self, dt)
        if self.tab ~= tab and (query ~= "" or kind ~= nil) then
            query, kind = "", nil
            refill()
        end
        return open
    end

    local function draw_search(y)
        local G, C = Look.page, Look.colors
        local x, w, h = G.list_x, G.list_w, G.bar_h
        Draw.rect(x, y, w, h, { 255, 255, 255, if typing then 0.2 else 0.1 })
        Draw.rect(x, y + h - 3, w, 3, C.pink)
        local bw, bh = Draw.button_size("btn_y", h * 0.6)
        Draw.icon("btn_y", x + h * 0.2, y + h * 0.2, bw, bh)
        local size, left = Draw.cap_size(G.text_cap, "plain"), x + h * 0.4 + bw
        local text = if query ~= "" or typing then query else "Search " .. #(if page.tab == 2 then stock else every) .. " cars"
        UI.text(text, left, y + (h - G.text_cap) / 2, { size = size, capline = true })
        if typing and typing.t % 1 < 0.6 then
            Draw.rect(left + Draw.measure(text, size, "plain") + 4, y + h * 0.22, 3, h * 0.5, C.pink)
        end
    end

    -- The page as the kit draws it, with a button for the highlighted row and the car's photo under its
    -- details. Behind a menu only the car is drawn: the game has room for 400 sprites a frame.
    local draw_page = page.draw
    function page.draw(self, on_top)
        local list = self:list()
        local row = list and list.rows[list.selected]
        local G = Look.page
        local x = G.list_x + G.list_w + G.detail_gap
        self.extra_hints = row and row.hint and { { "accept", row.hint } }
        if on_top or (typing ~= nil and Input.device() == "keyboard") then
            local top = G.list_top
            G.list_top = if searchable() then top + G.bar_h + 8 else top
            local hints = Parts.hints
            function Parts.hints(list, ...)
                if kind ~= nil or query ~= "" then
                    list[#list][2] = "Back" -- the kit says Exit, but here it goes back to the kinds
                end
                return hints(list, ...)
            end
            draw_page(self, on_top)
            Parts.hints = hints
            G.list_top = top
            if searchable() then
                draw_search(top)
            end
        else
            Parts.backdrop(false)
            if row ~= nil and row.model ~= nil then
                Parts.page_detail(row.detail, x)
            end
        end
        if row ~= nil and row.model ~= nil then
            local _, breaks = string.gsub(row.detail.body, "\n", "")
            draw_photo(row.model, x, G.body_cap_top + (breaks + 1) * G.body_pitch + 20, Draw.width() - x - 60)
        end
    end
    fill = function()
        page.tabs[2].list:set_rows(market_rows())
        page.tabs[3].list:set_rows(floor_rows())
        page.tabs[4].list:set_rows(desk_rows())
        page.tabs[5].list:set_rows(ship_rows())
    end
    return page
end
