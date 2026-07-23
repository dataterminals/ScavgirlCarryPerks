-- ScavgirlCarryPerks (UE4SS / "deluxe") — the CHAINED + GATED carry graft that a pak can't do.
--
-- At runtime, force-load OldMan's Pack Mule rig chain (and optionally Shaman's Carry Capacity line)
-- and append them to the LIVE ScavGirl RIG04 ("Equipment Gunrunner Rig") ChildSkills array. Result:
-- the hauler rigs / weight line hang off the END of her native rig line and are GATED behind it —
-- unlike the ROOT-graft pak variant, where they're separate root-level branches.
--
-- WHY RUNTIME: a pure pak graft onto RIG04 renders only ONE hop — the borrowed chain is never made
-- memory-resident by ScavGirl's hand-edited package, so Pack Mule showed but Heavy Container did not.
-- LoadAsset here makes the whole chain resident, so the game's native tree-walker renders it in full.
--
-- REQUIRES launching through MO2 with RE-UE4SS v3.0.1-894-g2172883 (the TFW-compatible pin) active.
-- Do NOT run alongside a ScavGirlCarryPerks PAK variant — both edit RIG04's children (would duplicate).

local INCLUDE_SHAMAN = true   -- true = deluxe (rigs + Carry Capacity v1-v4); false = rigs only

local ROOT      = "/Game/FW/Player/Skills/ActiveCharacters/"
local RIG04_PKG = ROOT .. "ScavGirl/SkillData/Rigs/SD_Skill_ScavGirl_RIG04_AllowUse"
local RIG04_OBJ = RIG04_PKG .. ".SD_Skill_ScavGirl_RIG04_AllowUse"

-- packages to force-load so the whole borrowed chain is memory-resident (fixes the pak one-hop wall)
local BORROW = {
    ROOT .. "OldMan/SkillData/Rigs/SD_Skill_OldMan_RIG03_AllowUse",   -- Pack Mule (the attach head)
    ROOT .. "OldMan/SkillData/Rigs/SD_Skill_OldMan_RIG04_AllowUse",   -- Heavy Container Gunrunner
}
-- the cross-tree edge(s) to add onto RIG04 (short FName for the idempotency check)
local ADD = { "SD_Skill_OldMan_RIG03_AllowUse" }
if INCLUDE_SHAMAN then
    for _, v in ipairs({ "v1", "v2", "v3", "v4" }) do
        BORROW[#BORROW + 1] = ROOT .. "Shaman/SkillData/PackMule/SD_Skill_Shaman_PackMule_" .. v
    end
    ADD[#ADD + 1] = "SD_Skill_Shaman_PackMule_v1"
end

local function log(msg) print("[SCP] " .. msg .. "\n") end

local function alreadyChild(children, shortName)
    local ok, num = pcall(function() return children:GetArrayNum() end)
    if not ok then return false end
    for i = 1, num do
        local c = children[i]
        if c and c:IsValid() and c:GetFName():ToString() == shortName then return true end
    end
    return false
end

local function applyGraft()
    -- 1) force-load RIG04 + the borrowed chain so every node is memory-resident
    pcall(function() LoadAsset(RIG04_PKG) end)
    for _, pkg in ipairs(BORROW) do pcall(function() LoadAsset(pkg) end) end

    -- 2) resolve the live RIG04 object
    local rig04 = StaticFindObject(RIG04_OBJ)
    if not rig04 or not rig04:IsValid() then log("RIG04 not resolvable yet (will retry on next spawn)"); return end
    local ok, children = pcall(function() return rig04.ChildSkills end)
    if not ok or not children then log("RIG04 has no readable ChildSkills"); return end

    -- 3) append each missing edge — indexed assignment past the end GROWS the TArray (PR #436); idempotent
    for _, shortName in ipairs(ADD) do
        if alreadyChild(children, shortName) then
            log(shortName .. " already present, skip")
        else
            local obj = FindObject("FWSkillDefinition", shortName)
            if obj and obj:IsValid() then
                local okAppend = pcall(function() children[children:GetArrayNum() + 1] = obj end)
                if okAppend then log("grafted " .. shortName .. " onto RIG04 (now " .. children:GetArrayNum() .. " children)")
                else log("FAILED to append " .. shortName) end
            else
                log(shortName .. " not resident after LoadAsset")
            end
        end
    end
end

-- Apply on every spawn/level load (native, reliably hookable), deferred + on the game thread so
-- lazily-loaded skill assets exist and UObject mutation is safe. Also once at load.
RegisterHook("/Script/Engine.PlayerController:ClientRestart", function()
    ExecuteWithDelay(1000, function() ExecuteInGameThread(applyGraft) end)
end)
ExecuteInGameThread(applyGraft)
log("loaded (INCLUDE_SHAMAN=" .. tostring(INCLUDE_SHAMAN) .. ")")
