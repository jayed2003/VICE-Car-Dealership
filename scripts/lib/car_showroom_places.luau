-- Where everything in car_showroom.luau is, recorded in the game (GTA VI 1.0.2.1). Data only.
-- Headings are in radians. A place you stand at is about 0.94 m above its floor.

local function spot(hall, x, y, z, h)
    -- fx, fy: where a customer stands to look at the car, in front of it
    return { name = hall, x = x, y = y, z = z, h = h, fx = x - math.sin(h) * 3.6, fy = y + math.cos(h) * 3.6 }
end

return {
    outside = { x = -583.182, y = 1444.453, z = 2.995 }, -- customers come from here
    inside = { x = -583.755, y = 1459.674, z = 2.990 }, -- just past the only door
    helper = { x = -586.0, y = 1462.5, z = 2.990 }, -- your partner waits here
    dropoff = { x = -546.705, y = 1503.322, z = 2.425, h = 2.350 }, -- stolen cars are taken in here
    ship = { -- where the truck of a shipment waits; its trailer stands straight behind it
        { name = "the docks", x = 613.533, y = -473.744, z = 5.137, h = 1.309 },
        { name = "the airport", x = -2792.911, y = 18.068, z = 4.555, h = 1.377 },
    },
    ship_drop = { x = -584.406, y = 1424.899, z = 3.255, h = 5.459 }, -- and where you bring it
    sign = { x = -585.361, y = 1453.178, z = 2.077, h = 5.516 },
    door = { x = -558.156, y = 1473.233, z = 6.990, h = 0.629 }, -- upstairs; h: as you come out of the office

    -- Lucretia Law Group, reached through the upstairs door
    office = { x = -534.603, y = 198.452, z = 7.144, h = 2.777 }, -- where you arrive, and the way back
    chair = { x = -535.224, y = 191.486, z = 6.202, h = 1.562 }, -- the desk chair, facing the PC
    wardrobe = { x = -533.952, y = 190.093, z = 6.204, h = 3.089 },

    -- where the showroom's own cars stand
    spots = {
        spot("Main 1", -578.343, 1465.447, 3.125, 2.893),
        spot("Main 2", -572.758, 1454.986, 2.439, 1.614),
        spot("Main 3", -584.423, 1474.951, 2.459, 0.040),
        spot("Main 4", -592.267, 1475.028, 2.814, 4.736),
        spot("Main 5", -564.522, 1454.340, 2.450, 0.049),
        spot("Main 6", -567.480, 1476.217, 2.606, 3.926),
        spot("Main 7", -582.000, 1483.391, 3.025, 1.605),
        spot("Side 1", -566.049, 1438.524, 2.597, 3.180),
        spot("Side 2", -558.691, 1445.571, 2.450, 3.156),
        spot("Side 3", -555.594, 1435.875, 2.834, 1.615),
        spot("Side 4", -562.167, 1429.118, 2.406, 1.629),
        spot("Back 1", -538.246, 1466.365, 2.597, 3.165),
        spot("Back 2", -533.994, 1470.574, 2.597, 3.380),
    },

    -- The dealership outfits by ped model: clothes only, never body, face or hair ("0x<variant><item>").
    outfits = {
        ["0xFBF1DAE41545B75D"] = { who = "Jason", clothes = "0x44E21C90A6FB1D31 0x44E21C904E5807F7 0xCB0C56D734CC5BA9 0x44E21C901CD3F55F" -- vise-validate: ignore
            .. " 0x1E2F0834AA3D323F 0x44E21C90F258974B 0x44E21C9079EEEBD3" }, -- vise-validate: ignore
        ["0x6B13B6B43F959856"] = { who = "Lucia", clothes = "0x44E21C909F11FEA0 0x44E21C906D3B06AC 0x0CA9532A739B0546 0x44E21C90E89C5F5F" -- vise-validate: ignore
            .. " 0x44E21C901D5192CC 0x44E21C904A5C93B6" }, -- vise-validate: ignore
    },
}
