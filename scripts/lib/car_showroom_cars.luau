-- The cars of car_showroom.luau. Data only: model, name, market value, and false if it is not taken at the drop-off.

return {
    -- The police versions of the models below, by the game's number for a version.
    police = {
        0x272B583F, 0x916E4C03, -- bison1800
        0x1FD2CC6C, -- buffalo
        0x845C4327, 0x84F29776, 0x6FCFC207, -- buffalo6
        0x5E3E0034, -- coquette4
        0x087D0BC4, 0x829DF565, -- gauntlet4
        0xF6263CCA, -- granger
        0x82D4A58C, -- landstalker2
        0x25A217E7, 0xFEB8CA15, 0xF8C7DE61, 0xA8CE1EF9, 0x8FAD92A8, 0xAA183385, -- lowline
        0xB6213FB3, -- montagne
        0xAA5C6802, -- tempesta
    },
    -- The kinds of car, in the order the computer lists them, and the models of each.
    kinds = {
        { "Super", "tempesta vitello italirsx thrax emerus furia zorrusso" },
        { "Sports", "grouse sugoi buffalo6 sultan tailgater2 schafters cypher elegy banshee comet7 coquette4 jugular "
            .. "paragon akane animus carbonizzare chavosxs coquette drafter fr36 futo growler neon penumbra "
            .. "penumbraff raiden schafter3 vectre vstr wymankitcar buffalo" },
        { "Sports classics", "infernus2 cheetah2 blista2 cometretro coquette2 mambagt sentinelclassic2 sungrazer transgressor" },
        { "Muscle", "dominator vigero3 gauntlet4 bogan buccaneer chino devanity deviant dominator7 dominator9 "
            .. "dominatorclassic gauntlet5 hermes hustler impaler5 impaler6 manana phoenix picador ruiner "
            .. "slamvan stallion stanier55 tulip tulip2 vamos" },
        { "Coupes and compacts", "greta pmp700 windsor2 zion2" },
        { "Sedans", "intruder primo asterope2 arcturus emperor feroci lasso meritlx parkland stanier willard woodland "
            .. "lowline" },
        { "SUVs", "granger3600lx baller2 toros jubilee vivanite aleutian allander astron baller8 cavalcade3 dorado "
            .. "dubsta granger gresleyxt landstalker2 mesa montagne montagnexl reblagts schutzen xls" },
        { "Off-road", "bandito bfinjection4 crawler dominatorbuggy hellion kamacho rancher rebel riata riataclassic" },
        { "Pickups", "sandkingxt caracara4x4 bison bison1800 bison3800 bison4 bison900 bobcatxl contender declasse500 "
            .. "ganado montagnepu reclaimer reclaimerclassic sandking_4dr walton yosemite yosemite1500" },
        { "Vans", "youga2 yougaxl" },
    },
    -- sold in Car Market
    dealer = {
        { "greta", "BF Greta", 18000 }, { "grouse", "'92 Willard Grouse", 21000 },
        { "intruder", "Karin Intruder", 24000 }, { "primo", "Albany Primo", 26000 },
        { "asterope2", "Karin Asterope GZ", 29000 }, { "sugoi", "Dinka Sugoi", 44000 },
        { "buffalo6", "'19 Bravado Buffalo", 46000 }, { "sultan", "Emperor Sultan", 48000 },
        { "dominator", "Vapid Dominator", 52000 }, { "tailgater2", "Obey Tailgater S", 62000 },
        { "sandkingxt", "Vapid Sandking XT", 68000 }, { "vigero3", "Declasse Vigero ZX", 72000 },
        { "schafters", "Benefactor Schafter S", 74000 }, { "granger3600lx", "Declasse Granger 3600LX", 79000, false },
        { "caracara4x4", "Vapid Caracara 4x4", 82000 }, { "gauntlet4", "Bravado Gauntlet Hellfire", 88000 },
        { "baller2", "Gallivanter Baller", 96000 }, { "cypher", "Ubermacht Cypher", 98000 },
        { "elegy", "'90 Annis Elegy", 110000 }, { "banshee", "Bravado Banshee", 118000 },
        { "comet7", "Pfister Comet S2", 135000 }, { "coquette4", "Invetero Coquette D10", 142000 },
        { "jugular", "Ocelot Jugular", 165000 }, { "toros", "Pegassi Toros", 210000 },
        { "paragon", "Ascot Paragon", 240000 }, { "infernus2", "'96 Pegassi Infernus", 310000 },
        { "jubilee", "Buckingham Jubilee", 320000 }, { "cheetah2", "'95 Grotti Cheetah", 390000 },
        { "tempesta", "Pegassi Tempesta", 540000 }, { "vitello", "Pegassi Vitello", 620000 },
        { "italirsx", "Grotti Itali RSX", 780000 }, { "thrax", "Truffade Thrax", 1900000 },
    },
    -- Only come in stolen: any other model is turned away at the drop-off. Ordinary cars only. Not here because the
    -- game uses the same model for a taxi, the army or the coast guard: stanierg2, minivan, patriot3, granger3600lx.
    street = {
        { "emerus", "Progen Emerus", 1250000 }, { "furia", "Piccia Furia", 1150000 },
        { "zorrusso", "Granforma Zorrusso", 1400000 }, { "akane", "Declasse Akane", 64000 },
        { "animus", "Obey Animus", 92000 }, { "carbonizzare", "Grotti Carbonizzare", 265000 },
        { "chavosxs", "Dinka Chavos XS", 38000 }, { "coquette", "Invetero Coquette", 128000 },
        { "drafter", "Obey 8F Drafter", 88000 }, { "fr36", "Fathom FR36", 42000 }, { "futo", "'85 Karin Futo", 24000 },
        { "growler", "Pfister Growler", 155000 },
        { "neon", "Pfister Neon", 125000 }, { "penumbra", "Maibatsu Penumbra", 32000 },
        { "penumbraff", "'97 Maibatsu Penumbra FF", 36000 }, { "raiden", "Coil Raiden", 118000 },
        { "schafter3", "Benefactor Schafter V12", 98000 },
        { "vectre", "Emperor Vectre", 72000 }, { "vstr", "Albany V-STR", 84000 },
        { "wymankitcar", "Reynolds Kit Car", 27000 }, { "blista2", "'85 Dinka Blista", 14000 },
        { "cometretro", "'88 Pfister Comet", 145000 }, { "coquette2", "'64 Invetero Coquette", 160000 },
        { "mambagt", "'64 Declasse Mamba GT", 420000 }, { "sentinelclassic2", "'85 Ubermacht Sentinel", 46000 },
        { "sungrazer", "'61 Sirius Sungrazer", 230000 }, { "transgressor", "'67 Transgressor", 380000 },
        { "bogan", "Bravado Bogan", 34000 }, { "buccaneer", "'65 Albany Buccaneer", 38000 },
        { "buffalo", "'07 Bravado Buffalo", 28000 }, { "chino", "'65 Dundreary Chino", 36000 },
        { "devanity", "'59 Albany Devanity", 62000 }, { "deviant", "'72 Schyster Deviant", 58000 },
        { "dominator7", "Vapid Dominator ASP", 78000 }, { "dominator9", "Vapid Dominator GT", 95000 },
        { "dominatorclassic", "'65 Vapid Dominator", 68000 }, { "gauntlet5", "'69 Bravado Gauntlet Custom", 74000 },
        { "hermes", "'50 Albany Hermes", 52000 }, { "hustler", "'32 Vapid Hustler", 56000 },
        { "impaler5", "'95 Declasse Impaler SZ", 22000 }, { "impaler6", "'80 Declasse Impaler", 19000 },
        { "manana", "'77 Albany Manana", 24000 }, { "phoenix", "'77 Imponte Phoenix", 44000 },
        { "picador", "'72 Declasse Picador", 23000 }, { "ruiner", "'82 Imponte Ruiner", 21000 },
        { "slamvan", "'56 Vapid Slamvan", 47000 }, { "stallion", "'68 Classique Stallion", 49000 },
        { "stanier55", "'55 Vapid Stanier", 45000 }, { "tulip", "'72 Declasse Tulip", 33000 },
        { "tulip2", "'78 Declasse Tulip M-100", 26000 }, { "vamos", "'74 Declasse Vamos", 42000 },
        { "pmp700", "Schyster PMP 700", 41000 },
        { "windsor2", "Buckingham Windsor Drop", 340000 }, { "zion2", "Ubermacht APOC", 54000 },
        { "arcturus", "'93 Dundreary Arcturus", 12000 },
        { "emperor", "'85 Albany Emperor", 9500 }, { "feroci", "'98 Karin Feroci", 11000 },
        { "lasso", "'90 Willard Lasso", 10500 }, { "meritlx", "'20 Declasse Impaler", 31000 },
        { "parkland", "'71 Declasse Parkland", 17000 },
        { "stanier", "'98 Vapid Stanier", 13000 },
        { "willard", "Transient", 16000 },
        { "woodland", "'85 Schyster Woodland", 10000 },
        { "lowline", "Vapid Lowline", 15500 },
        { "vivanite", "Karin Vivanite", 23000 }, { "aleutian", "Vapid Aleutian", 76000 },
        { "allander", "Karin Allander", 39000 }, { "astron", "Pfister Astron", 87000 },
        { "baller8", "Gallivanter Baller ST-D", 165000 }, { "cavalcade3", "Albany Cavalcade XL", 108000 },
        { "dorado", "Bravado Dorado", 45000 }, { "dubsta", "Benefactor Dubsta", 148000 },
        { "granger", "Declasse Granger", 58000 }, { "gresleyxt", "Bravado Gresley XT", 52000 },
        { "landstalker2", "Dundreary Landstalker XL", 71000 }, { "mesa", "Canis Mesa", 43000 },
        { "montagne", "Vapid Montagne", 48000 }, { "montagnexl", "Vapid Montagne XL", 54000 },
        { "reblagts", "Ubermacht Rebla GTS", 93000 },
        { "schutzen", "Benefactor Schutzen", 175000 }, { "xls", "Benefactor XLS", 112000 },
        { "bandito", "'77 BF Bandito", 18000 }, { "bfinjection4", "'73 Injection", 16000 },
        { "crawler", "'82 Canis Crawler", 26000 }, { "dominatorbuggy", "'67 Dominator Buggy", 48000 },
        { "hellion", "'95 Annis Hellion", 37000 }, { "kamacho", "Canis Kamacho", 65000 },

        { "rancher", "'86 Declasse Rancher", 15000 }, { "rebel", "'84 Karin Rebel", 14500 },
        { "riata", "Vapid Riata", 57000 }, { "riataclassic", "'70 Vapid Riata", 53000 },

        { "bison", "Bravado Bison", 44000 }, { "bison1800", "Bravado Bison 1800", 42000 },
        { "bison3800", "Bravado Bison 3800", 61000 }, { "bison4", "'95 Bravado Bison", 17000 },
        { "bison900", "'95 Bravado Bison 900", 15500 }, { "bobcatxl", "'84 Declasse Bobcat XL", 12500 },
        { "contender", "Karin Contender", 63000 }, { "declasse500", "'55 Declasse Bobcat 500", 41000 },
        { "ganado", "'70 Vapid Ganado", 29000 },
        { "montagnepu", "Vapid Montagne Pickup", 47000 }, { "reclaimer", "Vapid Reclaimer", 55000 },
        { "reclaimerclassic", "'70 Vapid Reclaimer", 31000 }, { "sandking_4dr", "Vapid Sandking XL", 73000 },
        { "walton", "'81 Declasse Walton", 13000 }, { "yosemite", "'67 Declasse Yosemite", 39000 },
        { "yosemite1500", "Declasse Yosemite 1500", 59000 },
        { "youga2", "'74 Bravado Youga", 20500 },
        { "yougaxl", "'79 Bravado Youga XL", 21500 },
    },
}
