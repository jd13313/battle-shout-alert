local _, class = UnitClass("player")
if class ~= "WARRIOR" then return end

local BATTLE_SHOUT = 6673        -- rank 1, used to get the localized name and icon
local DEFAULT_DURATION = 120     -- replaced by the real duration once buff is seen
local SOUND_EVERY = 5            -- seconds between warning sounds

local spellName
local expiresAt = 0              -- when we believe the buff ends (GetTime clock)
local lastSound = 0
local testUntil = 0

local function isSecret(value)
    return issecretvalue ~= nil and issecretvalue(value)
end

local alert = CreateFrame("Frame", nil, UIParent)
alert:SetSize(64, 64)
alert:SetPoint("CENTER", 0, 160)
alert:SetFrameStrata("HIGH")
alert:Hide()

local icon = alert:CreateTexture(nil, "ARTWORK")
icon:SetAllPoints()

local text = alert:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
text:SetPoint("TOP", alert, "BOTTOM", 0, -6)
text:SetTextColor(1, 0.2, 0.2)
text:SetText("BATTLE SHOUT!")

-- Refresh expiresAt from the real buff when the game lets us see it.
local function readBuff()
    local restricted = C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()
    if C_Secrets and C_Secrets.ShouldSpellAuraBeSecret then
        restricted = C_Secrets.ShouldSpellAuraBeSecret(spellName)
    end
    local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", spellName, "HELPFUL")
    if not ok then return end

    if aura then
        local expiration, duration = aura.expirationTime, aura.duration
        if isSecret(expiration) or isSecret(duration) then return end
        expiresAt = expiration
        local source = aura.sourceUnit
        if not isSecret(source) and source == "player" and duration > 0 then
            BattleShoutAlertDB.duration = duration
        end
    elseif not restricted then
        -- "Not found" only means something when buffs are readable.
        expiresAt = 0
    end
end

local function playWarning()
    PlaySound(SOUNDKIT.RAID_WARNING, "Master")
end

local function update()
    spellName = spellName or C_Spell.GetSpellName(BATTLE_SHOUT)
    if not spellName then return end

    readBuff()

    local now = GetTime()
    local missing = UnitAffectingCombat("player")
        and not UnitIsDeadOrGhost("player")
        and C_Spell.GetSpellInfo(spellName) ~= nil   -- only if you've learned it
        and now >= expiresAt

    if missing or now < testUntil then
        icon:SetTexture(C_Spell.GetSpellTexture(BATTLE_SHOUT))
        alert:Show()
        if now - lastSound >= SOUND_EVERY then
            lastSound = now
            playWarning()
        end
    else
        alert:Hide()
        lastSound = 0
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_DEAD")
events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
events:SetScript("OnEvent", function(_, event, _, _, spellID)
    if event == "PLAYER_LOGIN" then
        BattleShoutAlertDB = BattleShoutAlertDB or {}
        C_Timer.NewTicker(0.2, update)
    elseif event == "PLAYER_DEAD" then
        expiresAt = 0
    elseif spellName and not isSecret(spellID) and C_Spell.GetSpellName(spellID) == spellName then
        expiresAt = GetTime() + (BattleShoutAlertDB.duration or DEFAULT_DURATION)
    end
end)

SLASH_BATTLESHOUTALERT1 = "/bsa"
SlashCmdList.BATTLESHOUTALERT = function()
    testUntil = GetTime() + 3
    print("Battle Shout Alert: showing a 3 second test.")
end
