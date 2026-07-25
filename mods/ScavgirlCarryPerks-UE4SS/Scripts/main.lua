-- ScavgirlCarryPerks (UE4SS / "deluxe") — the CHAINED + GATED carry graft that a pak can't do.
--
-- Runtime graft: force-load OldMan's Pack Mule rig chain (+ optionally Shaman's Carry Capacity line)
-- and append the attach-head(s) to the LIVE ScavGirl RIG04 ("Equipment Gunrunner Rig") ChildSkills.
-- The hauler rigs / weight line then hang off the END of her native rig line, GATED behind it —
-- unlike the ROOT-graft pak variant where they are separate root-level branches.
--
-- WHY RUNTIME: a pak graft onto RIG04 renders only ONE hop (borrowed descendants never become
-- memory-resident). Loading the chain at runtime makes it fully resident so the native tree-walker
-- renders it in full.
--
-- REQUIRES MO2 + RE-UE4SS v3.0.1-894-g2172883 (the TFW pin). Do NOT run with a ScavGirlCarryPerks
-- PAK variant (both touch RIG04 -> duplicate).
--
-- 2026-07-23 rev2: the first in-game run resolved RIG04 but the BORROWED nodes came back "not
-- resident after LoadAsset" (they were looked up with FindObject(class,short) — a different call
-- than the StaticFindObject(full) that resolved RIG04). This revision: resolves borrowed nodes the
-- same proven way (full object path), consumes LoadAsset's return value when it hands one back, and
-- PROBES the API + prints what is actually resident, so a single run pins down load-vs-resolve.

local INCLUDE_SHAMAN = true   -- true = deluxe (rigs + Carry Capacity v1-v4); false = rigs only

local ROOT      = "/Game/FW/Player/Skills/ActiveCharacters/"
local RIG04_PKG = ROOT .. "ScavGirl/SkillData/Rigs/SD_Skill_ScavGirl_RIG04_AllowUse"
local RIG04_OBJ = RIG04_PKG .. ".SD_Skill_ScavGirl_RIG04_AllowUse"

-- Attach-heads we APPEND onto RIG04 (each with its full package path for reliable resolution).
local APPEND = {
    { pkg = ROOT .. "OldMan/SkillData/Rigs/SD_Skill_OldMan_RIG03_AllowUse", short = "SD_Skill_OldMan_RIG03_AllowUse" }, -- Pack Mule
}
-- Deeper nodes to force-load so the whole chain is resident and renders past one hop.
local CHAIN = {
    ROOT .. "OldMan/SkillData/Rigs/SD_Skill_OldMan_RIG04_AllowUse",   -- Heavy Container Gunrunner
}
if INCLUDE_SHAMAN then
    APPEND[#APPEND + 1] = { pkg = ROOT .. "Shaman/SkillData/PackMule/SD_Skill_Shaman_PackMule_v1", short = "SD_Skill_Shaman_PackMule_v1" }
    for _, v in ipairs({ "v2", "v3", "v4" }) do
        CHAIN[#CHAIN + 1] = ROOT .. "Shaman/SkillData/PackMule/SD_Skill_Shaman_PackMule_" .. v
    end
end

local function log(msg) print("[SCP] " .. msg .. "\n") end

-- Is `obj` a valid UObject userdata (not a bool/number LoadAsset might hand back)?
local function validObj(obj)
    if not obj or type(obj) == "boolean" or type(obj) == "number" then return false end
    local ok, valid = pcall(function() return obj:IsValid() end)
    return ok and valid
end

-- Resolve a borrowed skill node, force-loading if needed. Returns (obj, method) or (nil, reason).
local function resolveNode(pkg, short)
    local full = pkg .. "." .. short
    -- (a) already resident — exactly how RIG04 resolves
    local obj = StaticFindObject(full)
    if validObj(obj) then return obj, "resident" end
    -- (b) force-load by package path; use the returned object if LoadAsset hands one back
    local okp, retp = pcall(function() return LoadAsset(pkg) end)
    log(("  LoadAsset(pkg) %s -> ok=%s ret=%s"):format(short, tostring(okp), type(retp)))
    if validObj(retp) then return retp, "loadret(pkg)" end
    obj = StaticFindObject(full); if validObj(obj) then return obj, "load(pkg)+find" end
    -- (c) some builds want the full object path handed to LoadAsset
    local okf, retf = pcall(function() return LoadAsset(full) end)
    log(("  LoadAsset(full) %s -> ok=%s ret=%s"):format(short, tostring(okf), type(retf)))
    if validObj(retf) then return retf, "loadret(full)" end
    obj = StaticFindObject(full); if validObj(obj) then return obj, "load(full)+find" end
    -- (d) last resort: class + short-name lookup
    obj = FindObject("FWSkillDefinition", short); if validObj(obj) then return obj, "findshort" end
    return nil, ("UNRESOLVED (LoadAsset ok pkg=%s full=%s)"):format(tostring(okp), tostring(okf))
end

local function alreadyChild(children, shortName)
    local ok, num = pcall(function() return children:GetArrayNum() end)
    if not ok then return false end
    for i = 1, num do
        local c = children[i]
        if validObj(c) and c:GetFName():ToString() == shortName then return true end
    end
    return false
end

-- One-shot environment probe: what does this UE4SS pin expose, and are our nodes already resident?
local probed = false
local function probe()
    if probed then return end
    probed = true
    log(("api: LoadAsset=%s StaticFindObject=%s FindObject=%s FindAllOf=%s"):format(
        type(LoadAsset), type(StaticFindObject), type(FindObject), type(FindAllOf)))
    local ok, all = pcall(function() return FindAllOf("FWSkillDefinition") end)
    if ok and all then
        local n = 0; for _ in pairs(all) do n = n + 1 end
        log("FindAllOf(FWSkillDefinition) -> " .. n .. " resident")
        local want = {
            ["SD_Skill_OldMan_RIG03_AllowUse"] = true,
            ["SD_Skill_OldMan_RIG04_AllowUse"] = true,
            ["SD_Skill_Shaman_PackMule_v1"] = true,
        }
        for _, s in pairs(all) do
            if validObj(s) then local nm = s:GetFName():ToString(); if want[nm] then log("  already resident: " .. nm) end end
        end
    else
        log("FindAllOf(FWSkillDefinition) -> none/err")
    end
end

local function applyGraft()
    -- resolve the live RIG04 (her own tree is resident once she is loaded in-world)
    pcall(function() LoadAsset(RIG04_PKG) end)
    local rig04 = StaticFindObject(RIG04_OBJ)
    if not validObj(rig04) then log("RIG04 not resolvable yet (will retry on next spawn)"); return end
    local ok, children = pcall(function() return rig04.ChildSkills end)
    if not ok or not children then log("RIG04 has no readable ChildSkills"); return end
    local cok, cnum = pcall(function() return children:GetArrayNum() end)
    log("RIG04 resident; ChildSkills num=" .. (cok and tostring(cnum) or "?"))

    probe()

    -- force-load the deeper chain nodes so the tree renders past one hop
    for _, pkg in ipairs(CHAIN) do pcall(function() LoadAsset(pkg) end) end

    -- append each missing attach-head; indexed assignment past the end grows the TArray (PR #436); idempotent
    for _, entry in ipairs(APPEND) do
        if alreadyChild(children, entry.short) then
            log(entry.short .. " already present, skip")
        else
            local obj, how = resolveNode(entry.pkg, entry.short)
            if obj then
                local okA = pcall(function() children[children:GetArrayNum() + 1] = obj end)
                if okA then
                    local _, nnew = pcall(function() return children:GetArrayNum() end)
                    log(("grafted %s via %s (now %s children)"):format(entry.short, how, tostring(nnew)))
                else
                    log("FAILED to append " .. entry.short .. " (resolved via " .. how .. ")")
                end
            else
                log(entry.short .. " " .. how)
            end
        end
    end
end

-- Apply on every spawn/level load (native, reliably hookable), deferred + on the game thread.
RegisterHook("/Script/Engine.PlayerController:ClientRestart", function()
    ExecuteWithDelay(1000, function() ExecuteInGameThread(applyGraft) end)
end)
-- and once at load, in case we are already in-world (e.g. a UE4SS mod hot-reload)
ExecuteInGameThread(applyGraft)
log("loaded rev2 (INCLUDE_SHAMAN=" .. tostring(INCLUDE_SHAMAN) .. ")")
