-- What the game's own scripts do with your partner and with your cars, and how car_showroom.luau undoes or respects it.
-- nat: the mod's native call.

local M = {}

-- The game hides a playable character, takes their collision and freezes them by numbered orders (0 to 7), each placed
-- for a reason, and one order is enough. These are all the reasons in its scripts: first those on a partner, then the
-- rest, because some scripts pick theirs while they run.
local REASONS = {
    0x994EDFE1, 0x268DC584, 0xDB9A4EF3, 0xCD20D159, 0x360D78E7, 0x53D70DB0, 0x6EF17319, 0xD81C24BA, 0x792C2F10,
    0x12B6AD32, 0x27080225, 0x39ABDF3D, 0x9B210C12, 0x22AA3641, 0x91C62DA2, 0x2D223AF7, 0x787A04F0, 0x873E169D,
    0xB8033A30, 0x7B140A0C, 0x1F843B34, 0xE7A8CDF1, 0x8B52C44C, 0xEE3186AF, 0xD58CA81A, 0xEB70469C, 0x3B87E6A5,
    0x05DFEEA1, 0x08C22BDE, 0x0A373B7B, 0x0AB5C84D, 0x10DFF5F7, 0x1E1804F6, 0x1EC360F2, 0x1F1CFE57, 0x23CFA1D9,
    0x285918FC, 0x2FF13A71, 0x320488A8, 0x3F1AD693, 0x4558298E, 0x4688E4A2, 0x4D93D799, 0x5644B895, 0x5A5F31F9,
    0x5B7B1429, 0x5E107B26, 0x60F172BF, 0x66F9B315, 0x6853100B, 0x68F2E830, 0x69342474, 0x69A947E7, 0x6BF3E1E1,
    0x6E85766A, 0x710099F4, 0x72E73A29, 0x774BF99E, 0x77F6040E, 0x78975B2C, 0x7E32D3BD, 0x83EC2CC9, 0x85924433,
    0x87A53E58, 0x8F03F4F9, 0x913C96B6, 0x9433744A, 0x961E2E14, 0x96FDB369, 0x9BFD44E8, 0x9D7C5BDF, 0x9DFDE3DA,
    0xA65F57A9, 0xA8E09873, 0xAC310517, 0xAFBEEC04, 0xB48AC667, 0xB5DDD565, 0xBBEDA656, 0xBF544A02, 0xBFF74FEF,
    0xC9EC0B1E, 0xCCDD0C0A, 0xCF0CDD2F, 0xD2E3614A, 0xDE343EEE, 0xE2E2E4A8, 0xEA776004, 0xEECDBF0D, 0xF33E13F9,
    0xF6A77E46, 0xF6D60699, 0xF9EC8070, 0xFEDF9406,
}

-- Takes every such order back, as the game itself does when they meet you again.
function M.show(nat, e)
    local id = nat("PLAYER::_GET_PLAYER_ID_FROM_PED", "h->i32", e)
    if id ~= nil then
        for _, reason in ipairs(REASONS) do
            for order = 0, 7 do
                nat("PLAYER::_CLEAR_PLAYER_CHARACTER_STATE_REQUEST", "u32,i32,u32->", id, order, reason)
            end
        end
    end
    nat("ENTITY::SET_ENTITY_VISIBLE", "h,b->", e, true)
    nat("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", e, true, true, false)
    nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, false)
end

-- Where the game itself keeps a partner nobody needs: from there they can be fetched afresh.
function M.put_aside(nat, e)
    nat("PED::REMOVE_PED_FROM_GROUP", "h->", e)
    nat("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", e, false, false)
    nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, 4000, 4000, 2500, false, false, false, 0)
    nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
end

local OWN_CAR = { 0x05C88851, 0x2819DF1C, 0x4B4CB035 } -- its marks on your own cars: yours, storedvehicle, safehousevehicle

-- Whether a car has one of those. nil when the game does not say.
function M.marked(nat, e)
    for _, mark in ipairs(OWN_CAR) do
        local there = nat("DECORATOR::DECOR_EXIST_ON", "h,i32->b", e, mark)
        if there == nil then
            return nil
        elseif there and nat("DECORATOR::DECOR_GET_BOOL", "h,i32->b", e, mark) ~= false then
            return true
        end
    end
    return false
end

-- A car of yours or your partner's, parked: marked, or with an icon on the map.
function M.someones(nat, e)
    return M.marked(nat, e) == true or (nat("MAP::GET_BLIP_FROM_ENTITY", "h,u32->i32", e, 0xEA2BE367) or 0) > 0
end

return M
