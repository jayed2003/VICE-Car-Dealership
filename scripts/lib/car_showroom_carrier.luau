-- The car carriers: what truck and trailer, how big each car is and which car goes where. No game calls in here.
-- The top decks are put together from the game's own steel plates, trusses, posts and bars.

-- Smallest first. hitch: where the two are coupled, each in its own frame. part: the tow hitch the pickup gets.
-- front, rear: where the cars may stand on the trailer. lower, upper: under their tyres. over: how far the last car
-- may stick out at the back. middle: of the flat part of the deck, where a single car stands.
-- parts: { model, x, y, z, turned }, fixed to the trailer.
local PLATE, TRUSS, POST = "prop_am_steel_sheet_01a", "prefab_am_gantry_op_brace_01a", "prop_am_gate_park_02a_post" -- 2.7 x 6.7, 4.9 x 1.5, 1.95
local BAR, BEAM = "prefab_am_gantry_op_brace_03b", "prefab_am_gantry_op_brace_02b" -- 2.8 across, 4.9 along
local SIDE = math.pi / 2

local RIGS = {
    { name = "car trailer", most = 1, truck = "bison1800", part = 0x19B16147, trailer = "trailercar",
        hitch = { truck = { y = -3.25, z = -0.45 }, trailer = { y = 3.2, z = 0.086 } },
        front = 2.45, rear = -3.55, middle = -0.95, lower = 0.17, over = 0.1 },
    { name = "short carrier", most = 4, truck = "bison3800", part = 0xC1EC445A, trailer = "trailergooseneck",
        hitch = { truck = { y = -1.893, z = -0.205 }, trailer = { y = 8.633, z = -0.173 } },
        front = 5.98, rear = -4.75, lower = 0.01, upper = 1.67, over = 0.45, parts = {
            { PLATE, 0.06, -1.40, 1.63 }, { PLATE, 0.06, 2.75, 1.62 },
            { TRUSS, 1.43, -1.765, 0.91, SIDE }, { TRUSS, 1.43, 3.115, 0.91, SIDE },
            { TRUSS, -1.43, -1.765, 0.91, -SIDE }, { TRUSS, -1.43, 3.115, 0.91, -SIDE },
            { POST, 1.51, -4.65, -0.02 }, { POST, 1.51, 0.675, -0.02 }, { POST, 1.51, 6.0, -0.02 },
            { POST, -1.51, -4.65, -0.02, math.pi }, { POST, -1.51, 0.675, -0.02, math.pi }, { POST, -1.51, 6.0, -0.02, math.pi },
            { BAR, 0, -4.67, 1.52 }, { BAR, 0, 6.04, 1.52 }, { BAR, 0, 6.04, 1.82 }, { BAR, 0, 6.04, 0.6 },
        } },
    -- body: of the game's versions of this trailer, the plain flat bed
    { name = "long carrier", most = 6, truck = "packer", trailer = "trailers", body = 0x73D01C70,
        hitch = { truck = { y = -3.102, z = 0.276 }, trailer = { y = 4.714, z = -0.110 } },
        front = 6.18, rear = -8.30, lower = 0.40, upper = 2.06, over = 0.45, parts = {
            { PLATE, 0.06, -4.95, 2.02 }, { PLATE, 0.06, -1.0, 2.01 }, { PLATE, 0.06, 2.95, 2.02 },
            { TRUSS, 1.43, -5.88, 1.3, SIDE }, { TRUSS, 1.43, -1.0, 1.3, SIDE }, { TRUSS, 1.43, 3.88, 1.3, SIDE },
            { TRUSS, -1.43, -5.88, 1.3, -SIDE }, { TRUSS, -1.43, -1.0, 1.3, -SIDE }, { TRUSS, -1.43, 3.88, 1.3, -SIDE },
            { POST, 1.51, -8.2, 0.37 }, { POST, 1.51, -3.44, 0.37 }, { POST, 1.51, 1.44, 0.37 }, { POST, 1.51, 6.2, 0.37 },
            { POST, -1.51, -8.2, 0.37, math.pi }, { POST, -1.51, -3.44, 0.37, math.pi }, { POST, -1.51, 1.44, 0.37, math.pi },
            { POST, -1.51, 6.2, 0.37, math.pi },
            { BAR, 0, -8.22, 1.91 }, { BAR, 0, 6.24, 1.91 }, { BAR, 0, 6.24, 2.21 }, { BAR, 0, 6.24, 1.0 },
            -- the bed ends 2 m before the last car does
            { PLATE, 0.06, -4.95, 0.345 }, { BEAM, 1.3, -5.86, 0.235, SIDE }, { BEAM, -1.3, -5.86, 0.235, SIDE }, { BAR, 0, -8.22, 0.235 },
        } },
}
local M = { rigs = RIGS, most = 6 }

local ROOF = 1.54 -- a taller car only fits on top
local GAP = 0.06

-- Centimetres: the car's back and front end from its middle, its tyres below its middle, its height; then its back,
-- front and lowest point as the game measures them, which is a little more.
local SIZE = {
    akane = { -188, 212, -81, 152, -196, 220, -78 }, aleutian = { -277, 255, -66, 190, -285, 263, -66 },
    allander = { -232, 229, -50, 170, -237, 237, -49 }, animus = { -250, 242, -34, 143, -258, 250, -35 },
    arcturus = { -247, 278, -47, 139, -253, 286, -48 }, asterope2 = { -241, 240, -50, 147, -248, 246, -50 },
    astron = { -236, 237, -42, 163, -244, 245, -44 }, baller2 = { -277, 241, -91, 183, -285, 249, -92 },
    baller8 = { -274, 235, -64, 185, -280, 243, -64 }, bandito = { -183, 191, -63, 144, -189, 195, -60 },
    banshee = { -251, 224, -58, 128, -259, 232, -59 }, bfinjection4 = { -218, 182, -69, 178, -223, 190, -73 },
    bison = { -279, 280, -55, 185, -287, 286, -54 }, bison1800 = { -291, 296, -85, 196, -299, 304, -85 },
    bison3800 = { -331, 323, -118, 197, -339, 331, -115 }, bison4 = { -266, 257, -136, 237, -274, 265, -138 },
    bison900 = { -256, 256, -79, 178, -264, 263, -79 }, blista2 = { -215, 233, -49, 141, -223, 241, -50 },
    bobcatxl = { -326, 262, -79, 190, -326, 269, -83 }, bogan = { -243, 240, -79, 138, -251, 248, -84 },
    buccaneer = { -290, 237, -39, 127, -298, 244, -36 }, buffalo = { -250, 250, -59, 133, -256, 258, -59 },
    buffalo6 = { -253, 256, -48, 149, -257, 264, -49 }, caracara4x4 = { -309, 317, -123, 214, -317, 325, -122 },
    carbonizzare = { -232, 229, -50, 134, -240, 237, -59 }, cavalcade3 = { -265, 266, -61, 187, -272, 274, -61 },
    chavosxs = { -237, 251, -64, 148, -243, 259, -63 }, cheetah2 = { -214, 237, -57, 121, -222, 245, -65 },
    chino = { -272, 279, -51, 137, -279, 287, -53 }, comet7 = { -223, 226, -39, 128, -231, 234, -43 },
    cometretro = { -222, 215, -26, 125, -230, 223, -28 }, contender = { -299, 327, -123, 230, -305, 335, -124 },
    coquette = { -228, 233, -26, 123, -236, 231, -34 }, coquette2 = { -245, 216, -26, 124, -253, 223, -27 },
    coquette4 = { -227, 241, -29, 118, -234, 249, -30 }, crawler = { -246, 204, -39, 190, -254, 212, -43 },
    cypher = { -230, 219, -34, 141, -236, 227, -35 }, declasse500 = { -278, 191, -74, 164, -282, 199, -75 },
    devanity = { -319, 253, -48, 142, -327, 261, -50 }, deviant = { -248, 253, -41, 128, -256, 261, -45 },
    dominator = { -259, 237, -30, 139, -266, 243, -30 }, dominator7 = { -219, 236, -41, 133, -227, 244, -44 },
    dominator9 = { -237, 248, -28, 136, -245, 256, -32 }, dominatorbuggy = { -249, 242, -61, 173, -253, 250, -70 },
    dominatorclassic = { -240, 234, -34, 140, -246, 240, -35 }, dorado = { -263, 227, -60, 186, -271, 234, -60 },
    drafter = { -235, 237, -52, 137, -241, 245, -51 }, dubsta = { -240, 226, -57, 200, -247, 231, -57 },
    elegy = { -227, 227, -33, 129, -233, 235, -33 }, emerus = { -269, 232, -28, 119, -275, 237, -30 },
    emperor = { -295, 241, -51, 154, -303, 249, -75 }, feroci = { -263, 249, -50, 148, -269, 257, -51 },
    fr36 = { -233, 233, -50, 136, -238, 237, -54 }, furia = { -217, 230, -35, 113, -225, 236, -36 },
    futo = { -203, 214, -58, 138, -210, 222, -49 }, ganado = { -281, 244, -42, 140, -289, 252, -45 },
    gauntlet4 = { -259, 251, -39, 144, -265, 259, -40 }, gauntlet5 = { -234, 256, -33, 132, -239, 264, -35 },
    granger = { -311, 284, -65, 187, -318, 292, -60 }, granger3600lx = { -285, 287, -43, 190, -290, 295, -46 },
    gresleyxt = { -297, 227, -78, 181, -305, 235, -78 }, greta = { -230, 231, -54, 145, -237, 239, -55 },
    grouse = { -236, 248, -75, 142, -244, 253, -77 }, growler = { -214, 224, -30, 125, -221, 232, -34 },
    hellion = { -253, 242, -62, 201, -261, 250, -67 }, hermes = { -287, 237, -37, 137, -295, 239, -40 },
    hustler = { -233, 196, -37, 154, -241, 204, -37 }, impaler5 = { -288, 256, -26, 141, -292, 260, -27 },
    impaler6 = { -270, 268, -46, 143, -275, 276, -51 }, infernus2 = { -228, 226, -54, 107, -236, 234, -54 },
    intruder = { -260, 248, -60, 150, -266, 254, -60 }, italirsx = { -220, 259, -34, 120, -228, 267, -41 },
    jubilee = { -279, 260, -54, 183, -287, 268, -55 }, jugular = { -259, 238, -43, 149, -267, 246, -43 },
    kamacho = { -293, 273, -72, 210, -299, 281, -75 }, landstalker2 = { -277, 279, -84, 195, -284, 287, -85 },
    lasso = { -232, 237, -34, 129, -240, 245, -35 }, lowline = { -276, 242, -51, 154, -284, 249, -58 },
    mambagt = { -216, 201, -39, 116, -224, 209, -39 }, manana = { -307, 252, -53, 132, -315, 258, -55 },
    meritlx = { -266, 245, -58, 147, -273, 253, -63 }, mesa = { -244, 234, -53, 175, -251, 242, -52 },
    montagne = { -294, 240, -76, 174, -302, 248, -81 }, montagnepu = { -272, 264, -104, 179, -280, 272, -105 },
    montagnexl = { -234, 241, -60, 170, -241, 249, -62 }, neon = { -235, 239, -61, 126, -243, 247, -64 },
    paragon = { -254, 244, -41, 139, -262, 252, -42 }, parkland = { -304, 260, -41, 145, -312, 268, -41 },
    penumbra = { -227, 230, -45, 137, -234, 238, -52 }, penumbraff = { -217, 224, -61, 124, -225, 230, -64 },
    phoenix = { -253, 252, -39, 124, -261, 257, -38 }, picador = { -280, 225, -63, 129, -288, 233, -66 },
    pmp700 = { -257, 244, -77, 150, -263, 248, -79 }, primo = { -271, 257, -54, 137, -279, 265, -55 },
    raiden = { -251, 243, -69, 145, -259, 251, -75 }, rancher = { -236, 235, -63, 193, -238, 240, -68 },
    rebel = { -254, 239, -61, 192, -253, 247, -64 }, reblagts = { -252, 241, -41, 178, -260, 249, -40 },
    reclaimer = { -322, 216, -94, 178, -329, 224, -93 }, reclaimerclassic = { -269, 232, -45, 181, -275, 240, -49 },
    riata = { -282, 250, -77, 227, -287, 258, -80 }, riataclassic = { -202, 182, -36, 184, -209, 190, -38 },
    ruiner = { -242, 244, -72, 125, -248, 249, -73 }, sandking_4dr = { -372, 336, -91, 208, -356, 344, -94 },
    sandkingxt = { -336, 336, -100, 212, -344, 344, -105 }, schafter3 = { -280, 251, -57, 150, -287, 259, -58 },
    schafters = { -230, 231, -50, 143, -238, 239, -54 }, schutzen = { -282, 283, -48, 136, -290, 291, -53 },
    sentinelclassic2 = { -208, 226, -46, 142, -216, 233, -50 }, slamvan = { -243, 238, -65, 190, -249, 244, -65 },
    stallion = { -272, 254, -50, 139, -279, 260, -59 }, stanier = { -285, 246, -61, 142, -293, 254, -62 },
    stanier55 = { -268, 243, -37, 157, -276, 251, -39 }, sugoi = { -236, 234, -33, 147, -244, 242, -40 },
    sultan = { -236, 211, -42, 153, -244, 219, -40 }, sungrazer = { -273, 219, -51, 130, -279, 225, -51 },
    tailgater2 = { -230, 218, -36, 136, -238, 226, -37 }, tempesta = { -210, 228, -34, 114, -218, 236, -33 },
    thrax = { -218, 235, -33, 126, -226, 241, -34 }, toros = { -247, 258, -50, 173, -255, 265, -55 },
    transgressor = { -259, 236, -30, 133, -267, 244, -32 }, tulip = { -268, 244, -39, 139, -276, 252, -40 },
    tulip2 = { -261, 229, -48, 133, -269, 234, -48 }, vamos = { -254, 230, -49, 131, -262, 235, -51 },
    vectre = { -242, 231, -35, 137, -250, 237, -34 }, vigero3 = { -240, 245, -39, 138, -248, 253, -42 },
    vitello = { -227, 251, -34, 115, -235, 259, -38 }, vivanite = { -270, 255, -61, 173, -275, 263, -60 },
    vstr = { -264, 236, -56, 147, -272, 244, -58 }, walton = { -244, 218, -34, 153, -252, 226, -35 },
    willard = { -241, 235, -77, 139, -248, 243, -78 }, windsor2 = { -273, 260, -44, 149, -281, 263, -44 },
    woodland = { -229, 248, -47, 180, -237, 256, -54 }, wymankitcar = { -204, 203, -41, 111, -209, 208, -43 },
    xls = { -260, 239, -90, 179, -267, 247, -92 }, yosemite = { -257, 231, -60, 165, -261, 237, -61 },
    yosemite1500 = { -281, 253, -48, 166, -285, 261, -52 }, youga2 = { -239, 240, -97, 199, -247, 248, -97 },
    yougaxl = { -222, 286, -52, 203, -230, 294, -52 }, zion2 = { -249, 235, -41, 135, -257, 243, -39 },
    zorrusso = { -234, 246, -59, 123, -241, 252, -56 },
}

M.size = SIZE

function M.tall(model)
    return SIZE[model][4] / 100 > ROOF
end

-- Where each car stands on this carrier, or nil and the reason.
local function pack(rig, models)
    local n = #models
    local long, tall = {}, 0
    for i, m in ipairs(models) do
        long[i] = (SIZE[m][2] - SIZE[m][1]) / 100
        tall += if M.tall(m) then 1 else 0
    end
    local room = rig.front - rig.rear + rig.over
    local best, score = nil, math.huge
    for mask = 0, if rig.upper then 2 ^ n - 1 else 0 do -- bit i: that car is on top
        local sum, count, fits = { 0, 0 }, { 0, 0 }, true
        for i = 1, n do
            local d = bit32.extract(mask, i - 1) + 1
            sum[d] += long[i] + (if count[d] > 0 then GAP else 0)
            count[d] += 1
            fits = fits and (d == 2 or rig.upper == nil or not M.tall(models[i]))
        end
        local s = math.max(sum[1], sum[2])
        if fits and s <= room and s < score then
            best, score = mask, s
        end
    end
    if best == nil then
        return nil, if tall > 2 then "Too many tall vehicles: they only fit on the top deck." else "These cars are too long together."
    end
    local places = {}
    for d = 1, 2 do
        local mine, sum = {}, 0
        for i = 1, n do
            if bit32.extract(best, i - 1) + 1 == d then
                table.insert(mine, i)
                sum += long[i]
            end
        end
        local gap = if #mine > 1 then math.clamp((rig.front - rig.rear - sum) / (#mine - 1), GAP, 0.35) else 0
        local y = rig.front
        if rig.middle ~= nil then -- not out over the ramps with a long one
            y = math.max(rig.middle + sum / 2, rig.rear - rig.over + sum)
        end
        for _, i in ipairs(mine) do
            places[i] = { x = 0, y = y - SIZE[models[i]][2] / 100, z = (if d == 2 then rig.upper else rig.lower) - SIZE[models[i]][3] / 100, top = d == 2 }
            y -= long[i] + gap
        end
    end
    return places
end

-- models: up to six; skip: { [carrier's name] = true } leaves that one out. Gives a list { x = 0, y, z } in the same
-- order, each car's middle in the trailer's own frame, and the smallest carrier that takes them. nil and the reason
-- if they do not fit.
function M.load(models, skip)
    local n = #models
    if n == 0 or n > M.most then
        return nil, if n == 0 then "No cars chosen." else "The carrier takes " .. M.most .. " cars."
    end
    for _, m in ipairs(models) do
        if SIZE[m] == nil then
            return nil, "This car cannot be shipped."
        end
    end
    local places, why
    for _, rig in ipairs(RIGS) do
        if n <= rig.most and not (skip and skip[rig.name]) then
            places, why = pack(rig, models)
            if places ~= nil then
                return places, rig
            end
        end
    end
    return nil, why
end

-- A mod may have put another car in the place of the game's. back, front, low: what the game measures for the one this
-- player has, in metres. The car is moved by the difference with ours, so it stands on the deck in its own space.
function M.fit(place, model, back, front, low)
    local s = SIZE[model]
    if front - back < 1 then
        return place.y, place.z -- the game did not say
    end
    return place.y - (back + front - (s[5] + s[6]) / 100) / 2, place.z - (low - s[7] / 100)
end

-- Where the trailer goes for a truck at x, y, z facing h (radians, as everywhere in this game).
function M.behind(rig, x, y, z, h)
    local back = rig.hitch.truck.y - rig.hitch.trailer.y
    return x - math.sin(h) * back, y + math.cos(h) * back, z + rig.hitch.truck.z - rig.hitch.trailer.z
end

return M
