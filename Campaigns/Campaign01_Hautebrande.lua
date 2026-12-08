local _, FEQ = ...

FEQ.CampaignManager:RegisterCampaign({
    id = "hautebrande_rives",
    order = 1,
    title = "Les Rives de Hautebrande",
    zoneLabel = "Montagnes d'Alterac / Contreforts de Hautebrande",
    levelRange = "LV 25-32",
    icon = "Interface\\Icons\\Ability_Hunter_Pet_Turtle",
    bannerColor = { 0.16, 0.30, 0.25 },
    bannerTexture = "Interface\\AddOns\\ForeverEpicQuests\\Media\\Banners\\hautebrande.tga",
    description = "Une premiere expedition aux abords des Contreforts de Hautebrande, sur la piste des Gueules d'acier.",
    sequentialQuests = true,
    quests = {
        {
            id = "hautebrande_destination",
            title = "Cap sur Hautebrande",
            description = "Des mouvements inhabituels ont ete signales a l'est des Contreforts de Hautebrande, le long de la riviere.\n\nRendez-vous sur place aux coordonnees indiquees pour inspecter les berges.",
            trigger = {
                type = "auto",
                sourceLabel = "Ordre de mission - Contreforts de Hautebrande",
                cooldown = 30,
            },
            steps = {
                {
                    id = "rejoindre_hautebrande",
                    title = "Rejoindre les berges",
                    description = "Rendez-vous aux Contreforts de Hautebrande (79.9, 55.7).",
                    objectives = {
                        {
                            id = "coords_hautebrande",
                            type = "coords",
                            text = "Atteindre les berges (79.9, 55.7)",
                            mapIDs = { 1416, 1424, 25 },
                            zoneNames = {
                                "Montagnes d'Alterac",
                                "Alterac Mountains",
                                "Contreforts de Hautebrande",
                                "Contreforts d'Hautebrande",
                                "Hillsbrad Foothills",
                            },
                            x = 79.9,
                            y = 55.7,
                            radius = 2.5,
                            requiredCount = 1,
                        },
                    },
                },
            },
        },
        {
            id = "hautebrande_gueule_acier",
            title = "Rencontre : Gueule d'acier",
            description = "En inspectant la rive, vous remarquez l'epaisse carapace d'une Gueule d'acier tapis dans les roseaux.\n\nSon agressivite semble liee a une perturbation recente dans la zone. Mettez-la hors d'etat de nuire pour securiser le secteur.",
            trigger = {
                type = "npc",
                npcID = 2408,
                npcName = "Gueule d'acier",
                npcNames = { "Gueule d'acier", "Gueule-d'acier", "Snapjaw" },
                onTarget = true,
                sourceLabel = "PNJ : Gueule d'acier",
                cooldown = 20,
            },
            steps = {
                {
                    id = "maitriser_gueule_acier",
                    title = "Maitriser la Gueule d'acier",
                    description = "Vainquez une Gueule d'acier dans les Contreforts de Hautebrande.",
                    objectives = {
                        {
                            id = "kill_gueule_acier",
                            type = "kill",
                            text = "Vaincre une Gueule d'acier",
                            npcID = 2408,
                            npcName = "Gueule d'acier",
                            npcNames = { "Gueule d'acier", "Gueule-d'acier", "Snapjaw" },
                            requiredCount = 1,
                        },
                    },
                },
            },
        },
    },
})
