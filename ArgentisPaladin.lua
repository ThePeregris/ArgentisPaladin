-- [[ Argentis |cffF58CBAPaladin|r ]]
-- Author:  ThePeregris
-- Version: 1.0 (Ret/Prot portados do BadAzsPaladin + Holy criado do zero)
-- Target:  Turtle WoW (1.12 / LUA 5.0)
-- Requires: Argentis Core v1.11+

Argentis = Argentis or {}
Argentis.Paladin = {}

local Paladin = Argentis.Paladin
local Core = Argentis.Core
local UI = Argentis.UI

-- ==========================================
-- [0] DADOS: SEALS / BLESSINGS
-- ==========================================
local SealBuffIcons = {
    ["Seal of the Crusader"]   = "Spell_Holy_HolySmite",
    ["Seal of Wisdom"]         = "Spell_Holy_RighteousnessAura",
    ["Seal of Command"]        = "Ability_Warrior_InnerRage",
    ["Seal of Light"]          = "Spell_Holy_HealingAura",
    ["Seal of Justice"]        = "Spell_Holy_SealOfWrath",
    ["Seal of Righteousness"]  = "Ability_ThunderBolt"
}

local DebuffTextures = {
    ["Seal of the Crusader"] = "Spell_Holy_HolySmite",
    ["Seal of Wisdom"]       = "Spell_Holy_RighteousnessAura",
    ["Seal of Light"]        = "Spell_Holy_HealingAura",
    ["Seal of Justice"]      = "Spell_Holy_SealOfWrath"
}

local OpenerOptions = { "Seal of the Crusader", "Seal of Wisdom", "Seal of Light", "None" }
local MainOptions = { "Seal of Command", "Seal of Righteousness", "Seal of Wisdom" }

local BlessingOptions = {
    "Blessing of Might", "Blessing of Wisdom", "Blessing of Kings",
    "Blessing of Sanctuary", "Blessing of Light", "Blessing of Salvation"
}

local GreaterBlessings = {
    ["Blessing of Might"]     = "Greater Blessing of Might",
    ["Blessing of Wisdom"]    = "Greater Blessing of Wisdom",
    ["Blessing of Kings"]     = "Greater Blessing of Kings",
    ["Blessing of Sanctuary"] = "Greater Blessing of Sanctuary",
    ["Blessing of Light"]     = "Greater Blessing of Light",
    ["Blessing of Salvation"] = "Greater Blessing of Salvation"
}

-- ==========================================
-- [1] CACHE ANTI-TOGGLE (Holy Strike)
-- ==========================================
local PaladinSlotCache = { ["Holy Strike"] = false }

local function Paladin_RescanSlots()
    PaladinSlotCache["Holy Strike"] = false

    for i = 1, 120 do
        if HasAction(i) then
            local texture = GetActionTexture(i)
            if texture and string.find(texture, "Spell_Holy_Imbue") then
                local name = Core.GetActionName(i)
                if name == "Holy Strike" then
                    PaladinSlotCache["Holy Strike"] = i
                    break
                end
            end
        end
    end
end

local function Paladin_Cast(spellName)
    if spellName == "Holy Strike" then
        local slot = PaladinSlotCache["Holy Strike"]
        if slot and IsCurrentAction(slot) then return end
    end
    CastSpellByName(spellName)
end

-- Cura/buff numa unidade específica sem trocar seu alvo real de combate.
-- Padrão vanilla: cast sem alvo, depois SpellTargetUnit resolve o pending.
local function Paladin_CastOnUnit(spellName, unit)
    CastSpellByName(spellName)
    SpellTargetUnit(unit)
end

-- ==========================================
-- [2] HELPERS DE SEAL / SMART BUFF
-- ==========================================
local function Paladin_HasSeal()
    for _, icon in pairs(SealBuffIcons) do
        if Core.HasBuff("player", icon) then return true end
    end
    return false
end

local function Paladin_TargetHasOpenerDebuff()
    local db = ArgentisPalDB
    if db.Opener == "None" then return true end

    local texture = DebuffTextures[db.Opener]
    if not texture then return true end
    return Core.HasDebuff("target", texture)
end

-- ALT: buffa mouseover (se existir) ou você mesmo. CTRL+ALT = Greater
-- Blessing. Não altera seu alvo real (usa SpellTargetUnit).
local function Paladin_SmartBuff()
    local db = ArgentisPalDB
    local spell = db.Blessing

    if IsControlKeyDown() then
        local greater = GreaterBlessings[spell]
        if greater then spell = greater end
    end

    local unit = "player"
    if UnitExists("mouseover") and UnitIsVisible("mouseover") then
        unit = "mouseover"
    end

    Paladin_CastOnUnit(spell, unit)
end

-- ==========================================
-- [3] RETRIBUTION
-- ==========================================
function Paladin.Ret()
    local db = ArgentisPalDB
    if not db.Enabled or not db.Ret.Enabled then return end

    if IsAltKeyDown() then Paladin_SmartBuff(); return end

    Core.StartAttack()
    UIErrorsFrame:Clear()

    local mana = Core.GetManaPct("player")
    local thp = Core.GetHealthPct("target")
    local targetType = UnitCreatureType("target")

    if not Core.HasBuff("player", "Sanctity") then Paladin_Cast("Sanctity Aura") end

    if thp > 0 and thp <= 20 and Core.Ready("Hammer of Wrath") then
        Paladin_Cast("Hammer of Wrath"); return
    end

    if Core.Ready("Crusader Strike") then Paladin_Cast("Crusader Strike"); return end

    if (targetType == "Undead" or targetType == "Demon") and Core.Ready("Exorcism") then
        Paladin_Cast("Exorcism"); return
    end

    local openerDone = Paladin_TargetHasOpenerDebuff()
    local desiredSeal = db.Main
    if not openerDone and db.Opener ~= "None" then desiredSeal = db.Opener end
    if mana < 15 then desiredSeal = "Seal of Wisdom" end

    if Paladin_HasSeal() and Core.Ready("Judgement") then Paladin_Cast("Judgement"); return end
    if not Paladin_HasSeal() then Paladin_Cast(desiredSeal); return end

    if mana > 60 and Core.Ready("Holy Strike") then Paladin_Cast("Holy Strike") end
end

-- ==========================================
-- [4] PROTECTION
-- ==========================================
function Paladin.Prot()
    local db = ArgentisPalDB
    if not db.Enabled or not db.Prot.Enabled then return end

    if IsAltKeyDown() then Paladin_SmartBuff(); return end

    Core.StartAttack()
    UIErrorsFrame:Clear()

    local mana = Core.GetManaPct("player")

    if not Core.HasBuff("player", "SealOfFury") then Paladin_Cast("Righteous Fury"); return end
    if Core.Ready("Holy Shield") then Paladin_Cast("Holy Shield"); return end
    if Core.Ready("Crusader Strike") then Paladin_Cast("Crusader Strike"); return end

    if mana > db.Prot.ConsecrationManaThreshold and Core.Ready("Consecration") and CheckInteractDistance("target", 3) then
        Paladin_Cast("Consecration"); return
    end

    if Paladin_HasSeal() and Core.Ready("Judgement") then Paladin_Cast("Judgement"); return end

    local tankSeal = "Seal of Righteousness"
    if mana < 15 then tankSeal = "Seal of Wisdom" end
    if not Paladin_HasSeal() then Paladin_Cast(tankSeal); return end
end

-- ==========================================
-- [5] HOLY (cura — desenho novo, não existia no BadAzsPaladin)
-- ==========================================
-- Prioridade de alvo: mouseover amigo vivo > target amigo vivo > você.
local function Paladin_GetHealUnit()
    if UnitExists("mouseover") and UnitIsFriend("player", "mouseover") and not UnitIsDead("mouseover") then
        return "mouseover"
    end
    if UnitExists("target") and UnitIsFriend("player", "target") and not UnitIsDead("target") then
        return "target"
    end
    return "player"
end

function Paladin.Holy()
    local db = ArgentisPalDB
    if not db.Enabled or not db.Holy.Enabled then return end

    if IsAltKeyDown() then Paladin_SmartBuff(); return end

    UIErrorsFrame:Clear()

    local healUnit = Paladin_GetHealUnit()
    if not UnitExists(healUnit) then return end

    local hp = Core.GetHealthPct(healUnit)

    if hp <= db.Holy.EmergencyThreshold and Core.Ready("Lay on Hands") then
        Paladin_CastOnUnit("Lay on Hands", healUnit)
        return
    end

    if hp <= db.Holy.HolyLightThreshold then
        Paladin_CastOnUnit("Holy Light", healUnit)
        return
    end

    if hp <= db.Holy.FlashThreshold then
        Paladin_CastOnUnit("Flash of Light", healUnit)
        return
    end

    -- Cleanse: vanilla remove só Poison e Disease (Magic/Curse são de
    -- outras classes).
    if Core.Ready("Cleanse") then
        if Core.HasDebuffOfType(healUnit, "Poison") or Core.HasDebuffOfType(healUnit, "Disease") then
            Paladin_CastOnUnit("Cleanse", healUnit)
        end
    end
end

SLASH_AGPALR1 = "/agpal1"; SlashCmdList["AGPALR"] = Paladin.Ret
SLASH_AGPALP1 = "/agpal2"; SlashCmdList["AGPALP"] = Paladin.Prot
SLASH_AGPALH1 = "/agpal3"; SlashCmdList["AGPALH"] = Paladin.Holy

-- ==========================================
-- [6] PAINEL DE CONFIGURAÇÃO ("/ag paladin")
-- ==========================================
local function BuildGeneralTab(content, db)
    UI.CreateToggle(content, "ArgentisPaladin_EnabledCheck", "Módulo Ativo", 4, -4,
        function() return db.Enabled end,
        function(v) db.Enabled = v end)

    UI.CreateCycleButton(content, "ArgentisPaladin_BlessingCycle", "Blessing (ALT)", 4, -30,
        BlessingOptions,
        function() return db.Blessing end,
        function(v) db.Blessing = v end)

    local info = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    info:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -62)
    info:SetWidth(380)
    info:SetJustifyH("LEFT")
    info:SetText(
        "|cffffcc00Ret (Atalho 1)|r\nComando (macro): |cffffffff/agpal1|r\n\n" ..
        "|cffffcc00Prot (Atalho 2)|r\nComando (macro): |cffffffff/agpal2|r\n\n" ..
        "|cffffcc00Holy (Atalho 3)|r\nComando (macro): |cffffffff/agpal3|r\n\n" ..
        "ALT = Smart Buff (mouseover > você). CTRL+ALT = Greater Blessing."
    )
end

local function BuildRetTab(content, db)
    UI.CreateToggle(content, "ArgentisPaladin_RetEnabledCheck", "Ativo", 4, -4,
        function() return db.Ret.Enabled end,
        function(v) db.Ret.Enabled = v end)

    UI.CreateCycleButton(content, "ArgentisPaladin_OpenerCycle", "Seal de Abertura", 4, -34,
        OpenerOptions,
        function() return db.Opener end,
        function(v) db.Opener = v end)

    UI.CreateCycleButton(content, "ArgentisPaladin_MainCycle", "Seal Principal", 4, -60,
        MainOptions,
        function() return db.Main end,
        function(v) db.Main = v end)

    local rotation = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rotation:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -92)
    rotation:SetWidth(380)
    rotation:SetJustifyH("LEFT")
    rotation:SetText(
        "|cffffcc00Prioridade da Rotação|r\n" ..
        "Sanctity Aura > Hammer of Wrath (<20% HP alvo) > Crusader Strike > " ..
        "Exorcism (Undead/Demon) > Seal de Abertura (até debuff aplicado) > " ..
        "Judgement > Seal Principal > Holy Strike (dump de mana)."
    )
end

local function BuildProtTab(content, db)
    UI.CreateToggle(content, "ArgentisPaladin_ProtEnabledCheck", "Ativo", 4, -4,
        function() return db.Prot.Enabled end,
        function(v) db.Prot.Enabled = v end)

    UI.CreateSlider(content, "ArgentisPaladin_ProtConsecSlider", "Mana% mín. - Consecration", 4, -46,
        0, 100, 1,
        function() return db.Prot.ConsecrationManaThreshold end,
        function(v) db.Prot.ConsecrationManaThreshold = v end,
        30)

    local rotation = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rotation:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -78)
    rotation:SetWidth(380)
    rotation:SetJustifyH("LEFT")
    rotation:SetText(
        "|cffffcc00Prioridade da Rotação|r\n" ..
        "Righteous Fury > Holy Shield > Crusader Strike > Consecration " ..
        "(Mana% acima do slider) > Judgement > Seal de Tank (Righteousness/Wisdom)."
    )
end

local function BuildHolyTab(content, db)
    UI.CreateToggle(content, "ArgentisPaladin_HolyEnabledCheck", "Ativo", 4, -4,
        function() return db.Holy.Enabled end,
        function(v) db.Holy.Enabled = v end)

    UI.CreateSlider(content, "ArgentisPaladin_HolyEmergencySlider", "HP% - Lay on Hands", 4, -46,
        1, 100, 1,
        function() return db.Holy.EmergencyThreshold end,
        function(v) db.Holy.EmergencyThreshold = v end,
        20)

    UI.CreateSlider(content, "ArgentisPaladin_HolyHLSlider", "HP% - Holy Light", 4, -88,
        1, 100, 1,
        function() return db.Holy.HolyLightThreshold end,
        function(v) db.Holy.HolyLightThreshold = v end,
        50)

    UI.CreateSlider(content, "ArgentisPaladin_HolyFlashSlider", "HP% - Flash of Light", 4, -130,
        1, 100, 1,
        function() return db.Holy.FlashThreshold end,
        function(v) db.Holy.FlashThreshold = v end,
        90)

    local rotation = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rotation:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -160)
    rotation:SetWidth(380)
    rotation:SetJustifyH("LEFT")
    rotation:SetText(
        "|cffffcc00Prioridade da Cura|r\n" ..
        "Lay on Hands (emergência) > Holy Light (cura grande) > Flash of " ..
        "Light (topar vida) > Cleanse (Poison/Disease).\n\n" ..
        "Não ataca automaticamente — spec de cura pura."
    )
end

local paladinPanel = nil
local function TogglePaladinPanel()
    if not paladinPanel then
        paladinPanel = UI.CreatePanel("Argentis Paladin", ArgentisPalDB, {
            { title = "Geral", build = BuildGeneralTab },
            { title = "Ret",   build = BuildRetTab },
            { title = "Prot",  build = BuildProtTab },
            { title = "Holy",  build = BuildHolyTab }
        })
    end
    UI.TogglePanel(paladinPanel)
end

-- ==========================================
-- [7] INIT
-- ==========================================
local loadFrame = CreateFrame("Frame")
loadFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
loadFrame:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
loadFrame:SetScript("OnEvent", function()
    if event == "PLAYER_ENTERING_WORLD" then
        if not ArgentisPalDB then ArgentisPalDB = {} end
        Core.ApplyDefaults(ArgentisPalDB, {
            Enabled = true,
            Opener = "Seal of the Crusader",
            Main = "Seal of Command",
            Blessing = "Blessing of Might",
            Ret = { Enabled = true },
            Prot = { Enabled = true, ConsecrationManaThreshold = 30 },
            Holy = { Enabled = true, EmergencyThreshold = 20, HolyLightThreshold = 50, FlashThreshold = 90 }
        })

        Core.RegisterPanelCommand("paladin", TogglePaladinPanel)
        Core.RegisterModuleCommand("ArgentisPaladin", "/ag paladin")

        DEFAULT_CHAT_FRAME:AddMessage("|cffF58CBA[Argentis Paladin]|r v1.0 Loaded.")
        DEFAULT_CHAT_FRAME:AddMessage("|cffF58CBA[Argentis Paladin]|r Configuração: |cffffffff/ag paladin|r")
    end

    if event == "PLAYER_ENTERING_WORLD" or event == "ACTIONBAR_SLOT_CHANGED" then
        Paladin_RescanSlots()
    end
end)
