-- ============================================================
--  ARMYGG | AUTO RANK  (Pet Simulator 99)  -  single purpose
--  Made By armygg
--
--  Loader (paste this one line into your executor):
--    loadstring(game:HttpGet("https://raw.githubusercontent.com/Ghost9RA/armygg-hub/main/armygg_auto_rank.lua"))()
--
--  Optional: set getgenv().Config BEFORE the loader to override
--  any field of the config below.
-- ============================================================

getgenv().ArmyGG_IsRunning = false
local RUN_ID = tostring({}):sub(8) .. "_" .. tostring(os.time())
getgenv().ArmyGG_RunId = RUN_ID
local function alive()
    return getgenv().ArmyGG_IsRunning == true and getgenv().ArmyGG_RunId == RUN_ID
end

-- ================= CONFIG (defaults = armygg preset) =================
local function defaultConfig()
    return {
        FPSCap = 60, -- FPScap
        CPUSaver = true,
        Enchants = { "Criticals", "Tap Power", "Tap Power", "Criticals", "Treasure Hunter", "Lucky Eggs" },
        AutoOpen = { "Charm Stone", "Large Gift Bag", "Gift Bag", "Potion Bundle", "Enchant Bundle", "Toy Bundle", "Fruit Bundle", "Flag Bundle", "Large Enchant Bundle", "Large Potion Bundle", "Mini Chest" }, -- // Opening Gifts
        Lootbox = {}, -- // Opening Lootbox
        Potions = {"Diamonds", "Damage", "Treasure Hunter", "Lucky", "Walkspeed", "Coins", "The Cocktail"}, -- // Using Best Tier of Potion
        ConsumeFlag = {"Hasty Flag","Fortune Flag"},
        UseSprinkler = true,
        UltraMasteryPot = "Pets",
        AutoRank = {Enable = true, FastRank = 9},
        AutoUsePartyBox = false,
        BuyUpgrades = {Enabled = true, MaxCosts = 1000000},
        TimeTrials = {
            Enable = false, -- true/ false
            OpenChests = {1,2,3},
        },
        AutoMail = {
            Enable = false, -- true/false
            User = {""}, -- Your User for mail
            Items = {
              -- ["Name"] = { Class = "Classitem", Amount = Number },
            }
        },
        Webhook = {
            Enable = true, -- true/false
            HugeWebhookURL = "",
            TitanicWebhookURL = "",
            GargantuanWebhookURL = "",
            RankWebhookURL = "",
            TimeTrialWebhookURL = "",
            DiscordID  = "" -- Discord ID
        }
    }
end

local hadUserConfig = type(getgenv().Config) == "table"
local Config = hadUserConfig and getgenv().Config or defaultConfig()
local DEFAULTS = defaultConfig()

local function isArrayList(t)
    if type(t) ~= "table" then return false end
    if next(t) == nil then return true end
    return #t > 0
end

local function fillDefaults(dst, src)
    for k, v in pairs(src) do
        if dst[k] == nil then
            if type(v) == "table" then
                local c = {}
                fillDefaults(c, v)
                dst[k] = c
            else
                dst[k] = v
            end
        elseif type(v) == "table" and type(dst[k]) == "table" then
            if not isArrayList(v) then fillDefaults(dst[k], v) end
        end
    end
    return dst
end

fillDefaults(Config, DEFAULTS)
if type(Config.RankQuests) ~= "table" then
    Config.RankQuests = { Legendary = true, Hatch = true, Potion = true, Area = true, UpPotion = true, UpEnchant = true, Gold = true, Rainbow = true, Flag = true, Fruit = true, Comet = true, Jar = true, Pinata = true, Lucky = true }
else
    fillDefaults(Config.RankQuests, { Legendary = true, Hatch = true, Potion = true, Area = true, UpPotion = true, UpEnchant = true, Gold = true, Rainbow = true, Flag = true, Fruit = true, Comet = true, Jar = true, Pinata = true, Lucky = true })
end
getgenv().Config = Config

-- ================= SERVICES / MODULES =================
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local RS = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local UIS = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local VirtualUser = game:GetService("VirtualUser")
local vim = game:GetService("VirtualInputManager")

local Network = RS:WaitForChild("Network", 20)
if not Network then
    warn("[ArmyGG AutoRank] Network not found - join Pet Simulator 99 first.")
    return
end

local LibraryFolder = RS:WaitForChild("Library", 10)
local Library
pcall(function() Library = require(LibraryFolder) end)
local Client = LibraryFolder and LibraryFolder:FindFirstChild("Client")
local function req(name)
    if not Client then return nil end
    local m = Client:FindFirstChild(name)
    if not m then return nil end
    local ok, r = pcall(require, m)
    if ok then return r end
    return nil
end
local SaveModule = req("Save")
local RankCmds = req("RankCmds")
local PlayerPet = req("PlayerPet")
local CurrencyCmds = req("CurrencyCmds")
local RebirthCmds = req("RebirthCmds")
local RngEggCmds = req("RngEggCmds")
local MapCmds = req("MapCmds")
local PotionCmds = req("PotionCmds")
local EnchantCmds = req("EnchantCmds")

local function remote(name) return Network:FindFirstChild(name) end

-- ================= SMALL UTILS =================
local function getSave()
    if not SaveModule then return nil end
    local ok, d = pcall(SaveModule.Get)
    if ok and type(d) == "table" then return d end
    return nil
end

local function fmt(n)
    n = tonumber(n) or 0
    if n ~= n or n == math.huge or n == -math.huge then return "0" end
    local neg = n < 0
    if neg then n = -n end
    local units = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc", "Ud", "Dd" }
    local i = 1
    while n >= 1000 and i < #units do n = n / 1000; i = i + 1 end
    local s
    if i == 1 then s = tostring(math.floor(n + 0.5))
    elseif n >= 100 then s = string.format("%.0f", n)
    else s = string.format("%.2f", n) end
    return (neg and "-" or "") .. s .. units[i]
end

local function fmtTime(sec)
    sec = math.max(0, math.floor(sec or 0))
    return string.format("%02d:%02d:%02d", math.floor(sec / 3600), math.floor((sec % 3600) / 60), sec % 60)
end

local function safeCall(fn, ...)
    local ok, err = pcall(fn, ...)
    return ok, err
end

-- works for both RemoteEvent and RemoteFunction
local function callAny(r, ...)
    if not r then return end
    if r:IsA("RemoteFunction") then return r:InvokeServer(...) else return r:FireServer(...) end
end

-- ================= CONFIG FILE =================
local CONFIG_FILE = "ArmyGG_AutoRank_Config.json"
local function SaveConfig()
    if not writefile then return end
    pcall(function() writefile(CONFIG_FILE, HttpService:JSONEncode(Config)) end)
end
local function LoadConfigFile()
    if hadUserConfig then return end
    if not (isfile and isfile(CONFIG_FILE)) then return end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(CONFIG_FILE)) end)
    if ok and type(data) == "table" then fillDefaults(Config, data) end
end
LoadConfigFile()

-- ================= STAT READERS =================
local function readSaveNum(keys)
    local d = getSave()
    if not d then return nil end
    for _, k in ipairs(keys) do
        local v = d[k]
        if type(v) == "number" then return v end
    end
    return nil
end

local function getCoins()
    if CurrencyCmds then
        local ok, v = pcall(CurrencyCmds.Get, "Coins")
        if ok and type(v) == "number" then return v end
    end
    return readSaveNum({"Coins"}) or 0
end

local function getGems()
    if CurrencyCmds then
        local ok, v = pcall(CurrencyCmds.Get, "Diamonds")
        if ok and type(v) == "number" then return v end
    end
    return readSaveNum({"Diamonds", "Gems"}) or 0
end

local function getRebirth()
    if RebirthCmds then
        local ok, v = pcall(RebirthCmds.Get)
        if ok and type(v) == "number" then return v end
    end
    return readSaveNum({"Rebirths", "Rebirth"}) or 0
end

local function getRank()
    if RankCmds then
        local ok, v = pcall(RankCmds.GetMaxRank)
        if ok and type(v) == "number" then return v end
    end
    return readSaveNum({"Rank"}) or 1
end

local function getStars()
    return readSaveNum({"RankStars", "Stars", "Star"}) or 0
end

local function getStarsNeeded(rank)
    local out = nil
    pcall(function()
        local Ranks = LibraryFolder and LibraryFolder:FindFirstChild("Directory") and LibraryFolder.Directory:FindFirstChild("Ranks")
        if Ranks then
            local ok, dir = pcall(require, Ranks)
            if ok and type(dir) == "table" then
                local entry = dir[rank + 1] or dir[tostring(rank + 1)]
                if type(entry) == "table" then
                    out = tonumber(entry.StarsRequired or entry.Stars or entry.RequiredStars or entry.StarsToNext or entry.StarsNeeded)
                    if not out then
                        for k, v in pairs(entry) do
                            if type(v) == "number" and string.find(string.lower(tostring(k)), "star") then out = v break end
                        end
                    end
                end
            end
        end
    end)
    return out
end

local function getTotalRolls()
    local v = readSaveNum({"TotalRollsV3", "ChristmasRngRolls3", "TotalRollsV2", "ChristmasRngRolls2", "ChristmasRngRolls", "RngRolls", "RollCount", "TotalRolls"})
    if v then return v end
    return 0
end

local function getHatchedEggs()
    return readSaveNum({"EggsHatched", "HatchedEggs", "TotalHatched", "EggsOpened", "HatchCount"}) or 0
end

local function countInventoryItems(wantIds)
    local out = {}
    for k, _ in pairs(wantIds) do out[k] = 0 end
    local d = getSave()
    if not d or type(d.Inventory) ~= "table" then return out end
    for _, cat in pairs(d.Inventory) do
        if type(cat) == "table" then
            for _, it in pairs(cat) do
                if type(it) == "table" and it.id ~= nil and wantIds[it.id] then
                    out[it.id] = out[it.id] + (tonumber(it._am) or 1)
                end
            end
        end
    end
    return out
end

local function getDiceCounts()
    local c = countInventoryItems({ ["Lucky Dice"] = true, ["Lucky Dice II"] = true, ["Mega Lucky Dice"] = true, ["Mega Lucky Dice II"] = true })
    return c["Lucky Dice"] or 0, c["Lucky Dice II"] or 0, c["Mega Lucky Dice"] or 0, c["Mega Lucky Dice II"] or 0
end

local function getActivePotionIds()
    local out = {}
    if PotionCmds and type(PotionCmds.GetActivePotions) == "function" then
        local ok, list = pcall(PotionCmds.GetActivePotions)
        if ok and type(list) == "table" then
            for k, v in pairs(list) do
                if type(k) == "string" then out[k] = v end
                if type(v) == "table" then
                    local id = v.id or v.Id or v.name or v.Name or v.Potion
                    if type(id) == "string" then out[id] = v end
                elseif type(v) == "string" then out[v] = true end
            end
        end
    end
    return out
end


-- ================= PS99 HELPERS (from Akuma base, trimmed) =================
local function checkSuperComputer()
    local hasSC = false
    local d = getSave()
    if d and ((d.Rebirths and d.Rebirths >= 4) or (d.UnlockedZones and (d.UnlockedZones["74 | Tech City"] or d.UnlockedZones["100 | Void"]))) then hasSC = true end
    return hasSC
end
local HAS_SUPER_COMPUTER = checkSuperComputer()

local ZoneDict, ZoneNameByNum = {}, {}
pcall(function()
    local zDir = RS:FindFirstChild("__DIRECTORY") and RS.__DIRECTORY:FindFirstChild("Zones")
    if zDir then
        for _, mod in ipairs(zDir:GetDescendants()) do
            if mod:IsA("ModuleScript") then
                local numStr = string.match(mod.Name, "^(%d+)")
                local clean = string.match(mod.Name, "%d+%s*|%s*(.+)")
                if numStr and clean then local num = tonumber(numStr); ZoneDict[clean] = num; ZoneDict[mod.Name] = num; ZoneNameByNum[num] = clean end
            end
        end
    end
end)

local function getCurrentWorldBounds()
    local pId = game.PlaceId
    if pId == 8737899170 then return 1, 99 elseif pId == 16498369169 then return 100, 199 elseif pId == 17503543197 then return 200, 239 elseif pId == 140403681187145 or pId == 17720827393 then return 240, 999 end
    return 1, 999
end

local ROMAN_MAP = {["i"] = 1, ["ii"] = 2, ["iii"] = 3, ["iv"] = 4, ["v"] = 5, ["vi"] = 6, ["vii"] = 7, ["viii"] = 8, ["ix"] = 9, ["x"] = 10}
local function parseZip(zName)
    local num = tonumber(string.match(zName, "^(%d+)"))
    if num then return num end
    local ln = string.lower(zName)
    if string.find(ln, "shop") or string.find(ln, "spawn") then
        local pId = game.PlaceId
        if pId == 16498369169 then return 100 elseif pId == 17503543197 then return 200 elseif pId == 140403681187145 or pId == 17720827393 then return 240 else return 1 end
    end
    return ZoneDict[zName]
end

local CachedZones = nil
local function getAllZoneInstances()
    if CachedZones then return CachedZones end
    local zones = {}
    for _, mn in ipairs({"Map", "Map2", "Map3", "Map4"}) do
        local m = Workspace:FindFirstChild(mn)
        if m then for _, z in ipairs(m:GetChildren()) do if not string.find(string.lower(z.Name), "vip") then table.insert(zones, z) end end end
    end
    CachedZones = zones; return zones
end

local function getZoneInstanceByNumber(zNum)
    local fallback = nil
    for _, z in ipairs(getAllZoneInstances()) do
        if parseZip(z.Name) == zNum then
            if string.match(z.Name, "^(%d+)") then return z else fallback = z end
        end
    end
    return fallback
end

local function getZoneName(num)
    local pId = game.PlaceId
    if pId == 8737899170 and num == 1 then return "Spawn" elseif pId == 16498369169 and num == 100 then return "Tech Spawn" elseif pId == 17503543197 and num == 200 then return "Void Spawn" elseif (pId == 140403681187145 or pId == 17720827393) and num == 240 then return "Fantasy Spawn" end
    return ZoneNameByNum[num]
end

local function getHighestUnlockedZoneNumAndInst()
    local maxNum = -1
    local minZ, maxZ = getCurrentWorldBounds()
    local tm = player.PlayerGui:FindFirstChild("TeleportMap")
    if tm then
        for _, d in ipairs(tm:GetDescendants()) do
            if d.Name == "textHolder" then
                local tl, nl = d:FindFirstChild("Title"), d:FindFirstChild("Number")
                if tl and nl and tl:IsA("TextLabel") and nl:IsA("TextLabel") and tl.Text ~= "???" and tl.Text ~= "Locked" then
                    local nm = string.match(nl.Text, "%d+")
                    if nm then local n = tonumber(nm); if n and n >= minZ and n <= maxZ and n > maxNum then maxNum = n end end
                end
            end
        end
    end
    if maxNum == -1 then
        local d = getSave()
        if d and d.UnlockedZones then
            for zn, _ in pairs(d.UnlockedZones) do local n = parseZip(zn) if n and n >= minZ and n <= maxZ and n > maxNum then maxNum = n end end
        end
    end
    return maxNum, getZoneInstanceByNumber(maxNum)
end

local function isAreaUnlocked(req)
    if HAS_SUPER_COMPUTER then return true end
    local m = getHighestUnlockedZoneNumAndInst()
    return m >= req
end

getgenv().EggNameToNumber = {}
getgenv().EggNumberToName = {}
local GLOBAL_EGG_DATA = {}
local function loadEggData()
    local edl = {}
    local pId = game.PlaceId
    local eDir = RS:FindFirstChild("__DIRECTORY") and RS.__DIRECTORY:FindFirstChild("Eggs")
    if eDir then
        for _, mod in ipairs(eDir:GetDescendants()) do
            if mod:IsA("ModuleScript") then
                local s, d = pcall(require, mod)
                if s and type(d) == "table" and d.eggNumber then
                    local eNum = d.eggNumber; local iv = true
                    if pId == 8737899170 and eNum > 112 then iv = false elseif pId == 16498369169 and (eNum <= 112 or eNum >= 213) then iv = false elseif pId == 17503543197 and (eNum < 213 or eNum >= 240) then iv = false elseif (pId == 140403681187145 or pId == 17720827393) and eNum < 240 then iv = false end
                    if iv then
                        local cn = string.match(mod.Name, "|%s*(.+)") or mod.Name
                        getgenv().EggNameToNumber[cn] = eNum; getgenv().EggNumberToName[eNum] = cn
                        table.insert(edl, { name = cn, num = eNum, zoneNum = d.zoneNumber or eNum })
                    end
                end
            end
        end
    end
    table.sort(edl, function(a, b) return a.num < b.num end)
    GLOBAL_EGG_DATA = edl
end
pcall(loadEggData)

local function getPetsFromEgg(eggName)
    local pets = {}
    local eggsDir = RS:FindFirstChild("__DIRECTORY") and RS.__DIRECTORY:FindFirstChild("Eggs")
    if eggsDir and eggName then
        for _, mod in ipairs(eggsDir:GetDescendants()) do
            local cleanName = string.match(mod.Name, "|%s*(.+)") or mod.Name
            if cleanName == eggName then
                local s, d = pcall(require, mod)
                if s and type(d) == "table" then
                    local target = d.pets or d.Pets or d.drops or d.Drops or d.items or d.Items or d.rewards
                    if target and type(target) == "table" then
                        for _, p in pairs(target) do
                            if type(p) == "table" and (p[1] or p.id or p.name) then pets[tostring(p[1] or p.id or p.name)] = true
                            elseif type(p) == "string" then pets[p] = true end
                        end
                    end
                end
                break
            end
        end
    end
    return pets
end

local function getLiveUID(iName, tNum, cat, minAmt)
    local d = getSave()
    if d and d.Inventory and d.Inventory[cat] then
        for u, dt in pairs(d.Inventory[cat]) do
            if tostring(dt.id) == iName and (tonumber(dt.tn) or 1) == tonumber(tNum) and (tonumber(dt._am) or 1) >= (minAmt or 1) then return u end
        end
    end
    return nil
end

local function getMiscItemUID(iName, avoidShiny)
    local d = getSave()
    if d and d.Inventory then
        for _, c in ipairs({"Misc", "Lootbox", "Consumable", "Fruit", "Potion", "Pet"}) do
            if d.Inventory[c] then
                for u, dt in pairs(d.Inventory[c]) do
                    if tostring(dt.id) == iName and not (avoidShiny and dt.sh) then return u end
                end
            end
        end
    end
    return nil
end

local function findItemAny(iName)
    -- returns uid, itemData, category
    local d = getSave()
    if d and d.Inventory then
        for cat, inv in pairs(d.Inventory) do
            if type(inv) == "table" then
                for u, dt in pairs(inv) do
                    if type(dt) == "table" and (tostring(dt.id) == iName) then return u, dt, cat end
                end
            end
        end
    end
    return nil, nil, nil
end

local function getValidBreakZone(zoneInstance)
    local interact = zoneInstance:FindFirstChild("INTERACT")
    if interact then
        local spawnFolder = interact:FindFirstChild("BREAKABLE_SPAWNS")
        if spawnFolder then
            local main = spawnFolder:FindFirstChild("Main")
            if main then return main end
        end
    end
    return nil
end

local function getZonePosition(zInst)
    if not zInst then return Vector3.new(0,0,0) end
    if zInst:IsA("Model") or zInst:IsA("BasePart") then return zInst:GetPivot().Position end
    local i = zInst:FindFirstChild("INTERACT")
    if i then local sf = i:FindFirstChild("BREAKABLE_SPAWNS") if sf and sf:FindFirstChild("Main") then return sf.Main:GetPivot().Position end end
    local p = zInst:FindFirstChild("PERSISTENT")
    if p then local fp = p:FindFirstChildWhichIsA("BasePart", true) if fp then return fp.Position end end
    local ap = zInst:FindFirstChildWhichIsA("BasePart", true)
    if ap then return ap.Position end
    return Vector3.new(0,0,0)
end

local function getCurrentAreaNumber()
    local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return 0 end
    local ray = Workspace:Raycast(hrp.Position, Vector3.new(0, -100, 0), (function() local p = RaycastParams.new(); p.FilterDescendantsInstances = {player.Character, Workspace:FindFirstChild("__THINGS")}; p.FilterType = Enum.RaycastFilterType.Exclude; return p end)())
    if ray and ray.Instance then
        local c = ray.Instance
        while c and c ~= Workspace do
            if c.Parent and string.match(string.lower(c.Parent.Name), "map") then local n = parseZip(c.Name) if n then return n end end
            c = c.Parent
        end
    end
    local md, an = math.huge, 0
    for _, z in ipairs(getAllZoneInstances()) do local pos = getZonePosition(z); if pos ~= Vector3.new(0,0,0) then local dist = (hrp.Position - pos).Magnitude; if dist < md then md = dist; an = parseZip(z.Name) or 0 end end end
    return an
end

local function getMaxHatchAmount()
    local a = 1
    local d = getSave()
    if d then a = d.EggHatchCount or ((d.EggSlotsPurchased or 0) + 1) end
    return math.max(1, tonumber(a) or 1)
end

local function getBestEggNameForPlayer()
    local mZ = getHighestUnlockedZoneNumAndInst()
    if mZ == 100 then for i = #GLOBAL_EGG_DATA, 1, -1 do if GLOBAL_EGG_DATA[i].num == 113 then return GLOBAL_EGG_DATA[i].name end end end
    local bN, mE = nil, 0
    for _, e in ipairs(GLOBAL_EGG_DATA) do if e.zoneNum <= mZ and e.num > mE then mE = e.num; bN = e.name end end
    return bN
end

local function stealthTeleport(zInst)
    local c = player.Character or player.CharacterAdded:Wait()
    local hrp = c:WaitForChild("HumanoidRootPart", 5)
    if not hrp or not zInst then return false end
    local p = zInst:FindFirstChild("PERSISTENT"); if not p then return false end
    local tp = p:FindFirstChild("Teleport") or p:FindFirstChildWhichIsA("BasePart", true); if not tp then return false end
    local tCF = tp:IsA("Model") and tp:GetPivot() or tp.CFrame
    hrp.AssemblyLinearVelocity = Vector3.new(0,0,0); hrp.CFrame = tCF * CFrame.new(0, 15, 0)
    local bT = nil; local t = tick()
    repeat task.wait(0.1) local i = zInst:FindFirstChild("INTERACT") if i then local sf = i:FindFirstChild("BREAKABLE_SPAWNS") if sf then bT = sf:FindFirstChild("Main") end end until bT or (tick() - t > 3.5)
    if not bT then return false end
    pcall(function() Network.Pets_UnequipAll:FireServer() end); task.wait(0.1); pcall(function() Network.Pets_Restore:FireServer() end)
    hrp.AssemblyLinearVelocity = Vector3.new(0,0,0); hrp.CFrame = bT:IsA("Model") and bT:GetPivot() * CFrame.new(0, 5, 0) or bT.CFrame * CFrame.new(0, 5, 0)
    return true
end

local function forceTeleportToBestZone()
    local mN, bI = getHighestUnlockedZoneNumAndInst()
    if bI and stealthTeleport(bI) then return true end
    local zN = getZoneName(mN)
    if zN then pcall(function() Network.Teleports_RequestTeleport:InvokeServer(zN) end); task.wait(1.5); local rI = getZoneInstanceByNumber(mN); if rI then return stealthTeleport(rI) end return true end
    return false
end

local function teleportToZoneNum(zNum)
    local inst = getZoneInstanceByNumber(zNum)
    if inst and stealthTeleport(inst) then return true end
    local zN = getZoneName(zNum)
    if zN then pcall(function() Network.Teleports_RequestTeleport:InvokeServer(zN) end); task.wait(1.5); local rI = getZoneInstanceByNumber(zNum); if rI then return stealthTeleport(rI) end return true end
    return false
end

local function teleportToEgg(eName)
    local n = getgenv().EggNameToNumber[eName]; if not n then return end
    local cN = tostring(n) .. " - Egg Capsule"; local t = Workspace:FindFirstChild("__THINGS"); if not t then return end
    local pId, cap = game.PlaceId, nil
    if pId == 17503543197 then local ef = t:FindFirstChild("Eggs") if ef then cap = ef:FindFirstChild(cN, true) end end
    if not cap then local ze = t:FindFirstChild("ZoneEggs") if ze then cap = ze:FindFirstChild(cN, true) end end
    if not cap then local ef = t:FindFirstChild("Eggs") if ef then cap = ef:FindFirstChild(cN, true) end end
    local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    if cap and hrp then hrp.AssemblyLinearVelocity = Vector3.new(0,0,0); hrp.CFrame = cap:GetPivot() * CFrame.new(0, 4, 6) end
end

local function useSC()
    local pId = game.PlaceId
    return HAS_SUPER_COMPUTER and (pId == 16498369169 or pId == 17503543197 or pId == 140403681187145 or pId == 17720827393)
end

local function safeMachineFire(mTab, rName, uid, amt)
    local r = Network:FindFirstChild(rName); if not r then return end
    local el = Network:FindFirstChild("EventLog_Once")
    local uSC = useSC()
    if el then pcall(function() el:FireServer("OpenTab", uSC and "SuperMachine" or mTab) end) task.wait(0.1) end
    pcall(function() r:InvokeServer(uid, amt) end)
    if el then task.wait(0.1) pcall(function() el:FireServer("CloseTab", uSC and "SuperMachine" or mTab) end) end
end

local function performMachineAction(act, zNum, mName)
    local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart"); if not hrp then return end
    local pId = game.PlaceId; local uSC = useSC()
    if uSC then if pId == 16498369169 then zNum = 100 elseif pId == 17503543197 then zNum = 200 elseif pId == 140403681187145 or pId == 17720827393 then zNum = 240 end; mName = "SuperMachine" end
    getgenv().ArmyGG_MachineBusy = true; local o = hrp.CFrame; teleportToZoneNum(zNum); task.wait(0.5)
    local appr = Network:FindFirstChild("Machines: Mark Approached"); if appr and mName then pcall(function() appr:FireServer(mName) end) end
    pcall(act); task.wait(0.3); hrp.CFrame = o; getgenv().ArmyGG_MachineBusy = false
end

local function getBulkUpgradableItems(category, requiredCrafts, targetTierNum)
    local results = {}
    local orderList = category == "Potion" and {"Coins", "Damage", "Diamonds", "Lucky Eggs", "Treasure Hunter", "Speed"} or {"Treasure Hunter", "Tap Power", "Strong Pets", "Speed", "Magnet", "Lucky Eggs", "Diamonds", "Criticals", "Coins"}
    local craftsRemaining = requiredCrafts
    local d = getSave()
    if not (d and d.Inventory and d.Inventory[category]) then return results end
    if targetTierNum then
        local targetInputTier = targetTierNum - 1
        for _, name in ipairs(orderList) do
            for uid, item in pairs(d.Inventory[category]) do
                if tostring(item.id) == name and (tonumber(item.tn) or 1) == targetInputTier then
                    local possible = math.floor((tonumber(item._am) or 1) / 5)
                    if possible > 0 then
                        local take = math.min(possible, craftsRemaining)
                        table.insert(results, {uid = uid, name = name, crafts = take})
                        craftsRemaining = craftsRemaining - take
                        if craftsRemaining <= 0 then return results end
                    end
                end
            end
        end
    else
        for currentSearchTier = 1, 7 do
            for _, name in ipairs(orderList) do
                for uid, item in pairs(d.Inventory[category]) do
                    if tostring(item.id) == name and (tonumber(item.tn) or 1) == currentSearchTier then
                        local isMax = false
                        if category == "Potion" and name == "Speed" and currentSearchTier >= 3 then isMax = true end
                        if category == "Enchant" and name == "Magnet" and currentSearchTier >= 3 then isMax = true end
                        if category == "Enchant" and name == "Speed" and currentSearchTier >= 5 then isMax = true end
                        if currentSearchTier >= 8 then isMax = true end
                        if not isMax then
                            local possible = math.floor((tonumber(item._am) or 1) / 5)
                            if possible > 0 then
                                local take = math.min(possible, craftsRemaining)
                                table.insert(results, {uid = uid, name = name, crafts = take})
                                craftsRemaining = craftsRemaining - take
                                if craftsRemaining <= 0 then return results end
                            end
                        end
                    end
                end
            end
        end
    end
    return results
end

local function GetActiveRankQuests()
    local quests = {}
    local goalsSide = player.PlayerGui:FindFirstChild("GoalsSide")
    local holder = goalsSide and goalsSide:FindFirstChild("QuestsHolder", true)
    if holder then
        for _, item in pairs(holder:GetChildren()) do
            local titleLbl = item:FindFirstChild("Title", true) or item:FindFirstChild("Desc", true)
            if titleLbl and titleLbl.Text ~= "" then
                local text = string.lower(titleLbl.Text)
                if not string.find(text, "rankup ready") then
                    local questFullText = ""
                    for _, desc in ipairs(item:GetDescendants()) do
                        if desc:IsA("TextLabel") and desc.Text ~= "" then questFullText = questFullText .. " " .. string.lower(desc.Text) end
                    end
                    local prog, maxNum = 0, 1
                    local slash = string.char(47)
                    local pattern = "(%d+)%s*" .. slash .. "%s*(%d+)"
                    local pMatch, mMatch = string.match(questFullText, pattern)
                    if pMatch and mMatch then prog = tonumber(pMatch); maxNum = tonumber(mMatch)
                    else local n = string.match(text, "(%d+)"); maxNum = n and tonumber(n) or 1 end
                    local remaining = math.max(1, maxNum - prog)
                    table.insert(quests, {txt = text, prog = prog, remaining = remaining, raw = titleLbl.Text})
                end
            end
        end
    end
    return quests
end

local function getEquippedEnchants()
    local equipped = {}
    local d = getSave()
    if d and d.EquippedEnchants then
        for slotStr, uid in pairs(d.EquippedEnchants) do
            local slotNum = tonumber(string.match(slotStr, "%d+"))
            if slotNum then
                local eName, eTier, isTls = "Unknown", 1, false
                if d.Inventory and d.Inventory.Enchant and d.Inventory.Enchant[uid] then
                    eName = tostring(d.Inventory.Enchant[uid].id)
                    local tierRaw = tonumber(d.Inventory.Enchant[uid].tn)
                    if tierRaw then eTier = tierRaw else eTier = 99; isTls = true end
                end
                equipped[slotNum] = {name = eName, tier = eTier, uid = uid, isTierless = isTls}
            end
        end
    end
    return equipped
end

local function getEnchantMasteryLvl()
    local lvl = nil
    pcall(function()
        local masteryUI = player.PlayerGui:FindFirstChild("Main") and player.PlayerGui.Main:FindFirstChild("Mastery")
        if masteryUI then
            local enchantsFrame = masteryUI:FindFirstChild("Container", true) and masteryUI.Container:FindFirstChild("ItemsFrame") and masteryUI.Container.ItemsFrame:FindFirstChild("Enchants")
            if enchantsFrame and enchantsFrame:FindFirstChild("LevelTitle") then lvl = tonumber(string.match(enchantsFrame.LevelTitle.Text, "%d+")) end
        end
    end)
    return lvl
end


-- ================= UI (HUD + SETTINGS) =================
local CoreGui = game:GetService("CoreGui")
local targetGuiParent = CoreGui
if not pcall(function() local _ = CoreGui.Name end) then targetGuiParent = player:WaitForChild("PlayerGui") end
if type(gethui) == "function" then pcall(function() local h = gethui() if h then targetGuiParent = h end end) end
if targetGuiParent:FindFirstChild("ArmyGG_AutoRank") then pcall(function() targetGuiParent.ArmyGG_AutoRank:Destroy() end) end

local Screen = Instance.new("ScreenGui", targetGuiParent)
Screen.Name = "ArmyGG_AutoRank"
Screen.ResetOnSpawn = false
Screen.DisplayOrder = 999999
pcall(function() Screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling end)

local COL_BG = Color3.fromRGB(12, 12, 14)
local COL_HEAD = Color3.fromRGB(20, 20, 24)
local COL_GREEN = Color3.fromRGB(0, 190, 90)
local COL_OFF = Color3.fromRGB(44, 44, 52)
local COL_TEXT = Color3.fromRGB(255, 255, 255)
local COL_MUTED = Color3.fromRGB(165, 165, 175)
local COL_GOLD = Color3.fromRGB(255, 215, 90)

local function makeDrag(gui, handle)
    handle = handle or gui
    local dragging, dragInput, dragStart, startPos = false, nil, nil, nil
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if input.Target and input.Target:IsA("TextButton") and input.Target ~= handle then return end
            dragging = true; dragStart = input.Position; startPos = gui.Position
        end
    end)
    handle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then dragInput = input end
    end)
    UIS.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            gui.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
    UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end)
end

local function makeButton(parent, text, color, size, pos)
    local b = Instance.new("TextButton", parent)
    b.Text = text
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
    b.TextColor3 = COL_TEXT
    b.BackgroundColor3 = color or COL_OFF
    b.AutoButtonColor = true
    b.Size = size or UDim2.new(0, 110, 0, 26)
    b.Position = pos or UDim2.new(0, 0, 0, 0)
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
    return b
end

-- ---------- HUD (stats like the reference screenshot) ----------
local HUD = Instance.new("Frame", Screen)
HUD.Name = "HUD"
HUD.Size = UDim2.new(0, 480, 0, 208)
HUD.Position = UDim2.new(0.5, -240, 0, 56)
HUD.BackgroundColor3 = COL_BG
HUD.BackgroundTransparency = 0.08
HUD.BorderSizePixel = 0
HUD.Active = true
Instance.new("UICorner", HUD).CornerRadius = UDim.new(0, 6)
makeDrag(HUD)

local TimerLbl = Instance.new("TextLabel", HUD)
TimerLbl.Size = UDim2.new(1, 0, 0, 34)
TimerLbl.Position = UDim2.new(0, 0, 0, 4)
TimerLbl.BackgroundTransparency = 1
TimerLbl.Text = "00:00:00"
TimerLbl.TextColor3 = COL_TEXT
TimerLbl.Font = Enum.Font.GothamBlack
TimerLbl.TextSize = 28

local function makeStatLine(y)
    local l = Instance.new("TextLabel", HUD)
    l.Size = UDim2.new(1, -24, 0, 20)
    l.Position = UDim2.new(0, 12, 0, y)
    l.BackgroundTransparency = 1
    l.Text = ""
    l.TextColor3 = COL_TEXT
    l.Font = Enum.Font.GothamBold
    l.TextSize = 14
    l.TextXAlignment = Enum.TextXAlignment.Center
    l.RichText = true
    return l
end

local LblCoins = makeStatLine(40)
local LblRank = makeStatLine(62)
local LblHatch = makeStatLine(84)
local LblRolls = makeStatLine(106)
local LblZone = makeStatLine(128)
local LblRolled = makeStatLine(150)
LblRolled.TextColor3 = COL_GOLD

local SettingsBtn = makeButton(HUD, "⚙ Settings", COL_OFF, UDim2.new(0, 96, 0, 26), UDim2.new(0, 12, 1, -32))
local HideBtn = makeButton(HUD, "Hide GUI", COL_OFF, UDim2.new(0, 110, 0, 26), UDim2.new(0, 114, 1, -32))
local MadeBy = Instance.new("TextLabel", HUD)
MadeBy.Size = UDim2.new(0, 240, 0, 26)
MadeBy.Position = UDim2.new(1, -250, 1, -32)
MadeBy.BackgroundTransparency = 1
MadeBy.Text = "Made By armygg"
MadeBy.TextColor3 = COL_MUTED
MadeBy.Font = Enum.Font.GothamBold
MadeBy.TextSize = 12
MadeBy.TextXAlignment = Enum.TextXAlignment.Right

-- ---------- SETTINGS PANEL ----------
local Settings = Instance.new("Frame", Screen)
Settings.Name = "Settings"
Settings.Size = UDim2.new(0, 360, 0, 540)
Settings.Position = UDim2.new(1, -372, 0, 56)
Settings.BackgroundColor3 = COL_BG
Settings.BackgroundTransparency = 0.04
Settings.BorderSizePixel = 0
Settings.Active = true
Settings.Visible = false
Instance.new("UICorner", Settings).CornerRadius = UDim.new(0, 8)
makeDrag(Settings)

local SHead = Instance.new("Frame", Settings)
SHead.Size = UDim2.new(1, 0, 0, 36)
SHead.BackgroundColor3 = COL_HEAD
SHead.BorderSizePixel = 0
Instance.new("UICorner", SHead).CornerRadius = UDim.new(0, 8)
local STitle = Instance.new("TextLabel", SHead)
STitle.Size = UDim2.new(1, -50, 1, 0)
STitle.Position = UDim2.new(0, 12, 0, 0)
STitle.BackgroundTransparency = 1
STitle.Text = "ARMYGG | AUTO RANK"
STitle.TextColor3 = COL_TEXT
STitle.Font = Enum.Font.GothamBlack
STitle.TextSize = 15
STitle.TextXAlignment = Enum.TextXAlignment.Left
local SClose = Instance.new("TextButton", SHead)
SClose.Size = UDim2.new(0, 36, 1, 0)
SClose.Position = UDim2.new(1, -36, 0, 0)
SClose.BackgroundTransparency = 1
SClose.Text = "✖"
SClose.TextColor3 = Color3.fromRGB(220, 60, 60)
SClose.Font = Enum.Font.GothamBold
SClose.TextSize = 16

local SPage = Instance.new("ScrollingFrame", Settings)
SPage.Size = UDim2.new(1, -16, 1, -46)
SPage.Position = UDim2.new(0, 8, 0, 40)
SPage.BackgroundTransparency = 1
SPage.BorderSizePixel = 0
SPage.ScrollBarThickness = 3
SPage.CanvasSize = UDim2.new(0, 0, 0, 0)
local SLayout = Instance.new("UIListLayout", SPage)
SLayout.SortOrder = Enum.SortOrder.LayoutOrder
SLayout.Padding = UDim.new(0, 6)
SLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() SPage.CanvasSize = UDim2.new(0, 0, 0, SLayout.AbsoluteContentSize.Y + 10) end)

local uiRefreshers = {}
local orderCounter = 0
local function nextOrder() orderCounter = orderCounter + 1; return orderCounter end

local function addSection(text)
    local l = Instance.new("TextLabel", SPage)
    l.Size = UDim2.new(1, 0, 0, 24)
    l.BackgroundTransparency = 1
    l.Text = "▼ " .. text
    l.TextColor3 = COL_GOLD
    l.Font = Enum.Font.GothamBlack
    l.TextSize = 12
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.LayoutOrder = nextOrder()
    return l
end

local function addToggle(label, getter, setter)
    local btn = Instance.new("TextButton", SPage)
    btn.Size = UDim2.new(1, -4, 0, 30)
    btn.BackgroundColor3 = COL_OFF
    btn.Text = ""
    btn.AutoButtonColor = true
    btn.LayoutOrder = nextOrder()
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    local lbl = Instance.new("TextLabel", btn)
    lbl.Size = UDim2.new(1, -16, 1, 0)
    lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.TextColor3 = COL_TEXT
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    local function refresh()
        local on = getter() and true or false
        btn.BackgroundColor3 = on and COL_GREEN or COL_OFF
        lbl.Text = (on and "✅ " or "❌ ") .. label
    end
    btn.MouseButton1Click:Connect(function()
        setter(not (getter() and true or false))
        refresh()
        SaveConfig()
    end)
    table.insert(uiRefreshers, refresh)
    refresh()
    return btn
end

local function addInfo(labelGetter)
    local l = Instance.new("TextLabel", SPage)
    l.Size = UDim2.new(1, -4, 0, 26)
    l.BackgroundColor3 = Color3.fromRGB(26, 26, 32)
    l.Text = ""
    l.TextColor3 = COL_MUTED
    l.Font = Enum.Font.GothamBold
    l.TextSize = 12
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.LayoutOrder = nextOrder()
    Instance.new("UICorner", l).CornerRadius = UDim.new(0, 6)
    local p = Instance.new("UIPadding", l)
    p.PaddingLeft = UDim.new(0, 10)
    local function refresh() l.Text = labelGetter() end
    table.insert(uiRefreshers, refresh)
    refresh()
    return l
end

local StatusLbl = addInfo(function()
    return "Status: " .. tostring(getgenv().ArmyGG_Status or "idle")
end)

-- Auto Rank core controls
addToggle("Auto Rank", function() return Config.AutoRank.Enable end, function(v) Config.AutoRank.Enable = v end)
do
    local row = Instance.new("Frame", SPage)
    row.Size = UDim2.new(1, -4, 0, 32)
    row.BackgroundColor3 = COL_OFF
    row.BorderSizePixel = 0
    row.LayoutOrder = nextOrder()
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)
    local minus = makeButton(row, "◀", COL_OFF, UDim2.new(0, 40, 1, -4), UDim2.new(0, 2, 0, 2))
    local lbl = Instance.new("TextLabel", row)
    lbl.Size = UDim2.new(1, -88, 1, 0)
    lbl.Position = UDim2.new(0, 44, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.TextColor3 = COL_TEXT
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 12
    lbl.Text = "Fast Rank: " .. tostring(Config.AutoRank.FastRank)
    local plus = makeButton(row, "▶", COL_OFF, UDim2.new(0, 40, 1, -4), UDim2.new(1, -42, 0, 2))
    local function refresh() lbl.Text = "Fast Rank: " .. tostring(Config.AutoRank.FastRank) .. "  (1-10 speed)" end
    minus.MouseButton1Click:Connect(function() Config.AutoRank.FastRank = math.clamp((tonumber(Config.AutoRank.FastRank) or 5) - 1, 1, 10); refresh(); SaveConfig() end)
    plus.MouseButton1Click:Connect(function() Config.AutoRank.FastRank = math.clamp((tonumber(Config.AutoRank.FastRank) or 5) + 1, 1, 10); refresh(); SaveConfig() end)
    table.insert(uiRefreshers, refresh)
    refresh()
end

addSection("RANK QUEST TYPES")
local questToggles = { {"Legendary", "Legendary Pets"}, {"Hatch", "Hatch Eggs"}, {"Potion", "Drink Potions"}, {"Area", "Unlock Area"}, {"UpPotion", "Upgrade Potions"}, {"UpEnchant", "Upgrade Enchants"}, {"Gold", "Golden Pets"}, {"Rainbow", "Rainbow Pets"}, {"Flag", "Use Flags"}, {"Fruit", "Use Fruits"}, {"Comet", "Comet"}, {"Jar", "Coin Jar"}, {"Pinata", "Pinata"}, {"Lucky", "Lucky Block"} }
for _, qt in ipairs(questToggles) do
    local key = qt[1]
    addToggle(qt[2], function() return Config.RankQuests[key] end, function(v) Config.RankQuests[key] = v end)
end

addSection("EXTRAS")
addToggle("Auto Enchants", function() return type(Config.Enchants) == "table" and #Config.Enchants > 0 end, function(v) Config.Enchants = v and (DEFAULTS.Enchants) or {} end)
addToggle("Auto Open Gifts", function() return type(Config.AutoOpen) == "table" and #Config.AutoOpen > 0 end, function(v) Config.AutoOpen = v and (DEFAULTS.AutoOpen) or {} end)
addToggle("Open Lootbox", function() return type(Config.Lootbox) == "table" and #Config.Lootbox > 0 end, function(v) Config.Lootbox = v and (DEFAULTS.Lootbox or {}) or {} end)
addToggle("Use Potions", function() return type(Config.Potions) == "table" and #Config.Potions > 0 end, function(v) Config.Potions = v and (DEFAULTS.Potions) or {} end)
addToggle("Consume Flags", function() return type(Config.ConsumeFlag) == "table" and #Config.ConsumeFlag > 0 end, function(v) Config.ConsumeFlag = v and (DEFAULTS.ConsumeFlag) or {} end)
addToggle("Use Sprinkler", function() return Config.UseSprinkler end, function(v) Config.UseSprinkler = v end)
addToggle("Ultra Mastery Pot", function() return tostring(Config.UltraMasteryPot or "") ~= "" end, function(v) Config.UltraMasteryPot = v and "Pets" or "" end)
addToggle("Use Party Box", function() return Config.AutoUsePartyBox end, function(v) Config.AutoUsePartyBox = v end)
addToggle("Buy Upgrades", function() return Config.BuyUpgrades.Enabled end, function(v) Config.BuyUpgrades.Enabled = v end)
addToggle("Time Trials", function() return Config.TimeTrials.Enable end, function(v) Config.TimeTrials.Enable = v end)
addToggle("Auto Mail", function() return Config.AutoMail.Enable end, function(v) Config.AutoMail.Enable = v end)
addToggle("Webhook", function() return Config.Webhook.Enable end, function(v) Config.Webhook.Enable = v end)
addToggle("CPU Saver", function() return Config.CPUSaver end, function(v) Config.CPUSaver = v end)

local FloatBtn = makeButton(Screen, "⚡ armygg", Color3.fromRGB(18, 18, 22), UDim2.new(0, 110, 0, 30), UDim2.new(0.5, -55, 0, 8))
FloatBtn.Visible = false
FloatBtn.TextColor3 = COL_GOLD
makeDrag(FloatBtn)

local function refreshUI()
    for _, fn in ipairs(uiRefreshers) do pcall(fn) end
end

local function setGuiHidden(hidden)
    HUD.Visible = not hidden
    Settings.Visible = (not hidden) and Settings.Visible
    FloatBtn.Visible = hidden
end
HideBtn.MouseButton1Click:Connect(function() setGuiHidden(true) end)
FloatBtn.MouseButton1Click:Connect(function() setGuiHidden(false) end)
SettingsBtn.MouseButton1Click:Connect(function() Settings.Visible = not Settings.Visible end)
SClose.MouseButton1Click:Connect(function() Settings.Visible = false end)


-- ================= HUD STATS + WEBHOOK =================
local sessionStart = tick()
local gemsSamples = {}
local totalRollsStart, hatchedStart = nil, nil
local lastRolled = "-"
local rollCountSession = 0
local lastGemsRate = 0

local function scanPetName(...)
    local n = select("#", ...)
    for i = 1, n do
        local a = select(i, ...)
        if type(a) == "string" and #a > 0 and #a < 60 and not string.match(a, "^[%x%-]+$") then return a end
        if type(a) == "table" then
            local nm = a.id or a.Name or a.name or a.pet or a.Pet or a.PetName or a.DisplayName
            if type(nm) == "string" and #nm < 60 then return nm end
        end
    end
    return nil
end

if RngEggCmds then
    for _, sig in ipairs({"Rolled", "Landed", "Pressed"}) do
        pcall(function()
            local s = RngEggCmds[sig]
            if s and type(s.Connect) == "function" then
                s:Connect(function(...)
                    local nm = scanPetName(...)
                    if nm then lastRolled = nm; rollCountSession = rollCountSession + 1 end
                end)
            end
        end)
    end
end

local function updateGemsRate(g)
    local now = tick()
    table.insert(gemsSamples, {t = now, g = g})
    while #gemsSamples > 2 and now - gemsSamples[1].t > 60 do table.remove(gemsSamples, 1) end
    local first = gemsSamples[1]
    local dt = now - first.t
    if dt >= 2 then lastGemsRate = math.max(0, (g - first.g) / dt * 60) else lastGemsRate = 0 end
    return lastGemsRate
end

local function getZoneDisplay()
    local z = getCurrentAreaNumber()
    if z and z > 0 then return tostring(z) end
    if MapCmds and type(MapCmds.GetCurrentZone) == "function" then
        local ok, s = pcall(MapCmds.GetCurrentZone)
        if ok and s then return tostring(s) end
    end
    return "?"
end

local function sendWebhook(url, title, description, fields)
    if not (Config.Webhook.Enable and type(url) == "string" and #url > 20) then return end
    local rf = (syn and syn.request) or (http and http.request) or http_request or (fluxus and fluxus.request) or request
    if not rf then return end
    local ping = tostring(Config.Webhook.DiscordID or "")
    local content = description or title or "armygg"
    if #ping > 0 then content = "<@" .. ping .. "> " .. content end
    local payload = {
        ["content"] = content,
        ["username"] = "armygg | Auto Rank",
        ["embeds"] = {{ ["title"] = title or "armygg", ["description"] = description or "", ["color"] = 10181046, ["fields"] = fields or {} }}
    }
    if #ping > 0 then payload.allowed_mentions = { parse = {"users"} } end
    pcall(function()
        rf({ Url = url, Method = "POST", Headers = {["Content-Type"] = "application/json"}, Body = HttpService:JSONEncode(payload) })
    end)
end

local function webhookRank(rank)
    sendWebhook(Config.Webhook.RankWebhookURL, "RANK UP!", player.Name .. " reached rank " .. tostring(rank), {{ name = "Rank", value = tostring(rank), inline = true }})
end

-- ================= HUD UPDATE LOOP =================
task.spawn(function()
    local lastStatRefresh = 0
    while task.wait(0.25) do
        if not alive() then break end
        pcall(function() TimerLbl.Text = fmtTime(tick() - sessionStart) end)
        local hidden = not HUD.Visible
        local interval = (Config.CPUSaver and hidden) and 1.5 or 0.5
        if tick() - lastStatRefresh >= interval then
            lastStatRefresh = tick()
            pcall(function()
                local coins = getCoins()
                local gems = getGems()
                local gpm = updateGemsRate(gems)
                local rebirth = getRebirth()
                local rank = getRank()
                local stars = getStars()
                local need = getStarsNeeded(rank)
                local hatched = getHatchedEggs()
                local rolls = getTotalRolls()
                if totalRollsStart == nil then totalRollsStart = rolls; rollCountSession = 0 end
                if hatchedStart == nil then hatchedStart = hatched end
                local sessionRolls = math.max(0, rolls - totalRollsStart) + rollCountSession
                local sessionHatch = math.max(0, hatched - hatchedStart)
                local l1, l2, m1, m2 = getDiceCounts()
                local starsStr = need and (fmt(stars) .. "/" .. fmt(need)) or fmt(stars)
                LblCoins.Text = string.format("Coins: %s | Gems: %s | Gems/Min: %s", fmt(coins), fmt(gems), fmt(gpm))
                LblRank.Text = string.format("Rebirth: %s | Rank: %s | Stars: %s", tostring(rebirth), tostring(rank), starsStr)
                LblHatch.Text = string.format("Hatched Eggs: %s (+%s)", fmt(hatched), fmt(sessionHatch))
                LblRolls.Text = string.format("Rolls: Total: %s | Session: %s", fmt(rolls), fmt(sessionRolls))
                LblZone.Text = string.format("Zone: %s | Dices: L1:%s|L2:%s|M1:%s|M2:%s", getZoneDisplay(), fmt(l1), fmt(l2), fmt(m1), fmt(m2))
                LblRolled.Text = "Rolled: " .. tostring(lastRolled)
                if Settings.Visible then refreshUI() end
            end)
        end
    end
end)

-- rank up webhook watcher
task.spawn(function()
    local lastRank = getRank()
    while task.wait(2) do
        if not alive() then break end
        local r = getRank()
        if type(r) == "number" then
            if lastRank and r > lastRank then webhookRank(r) end
            lastRank = r
        end
    end
end)

-- rare pet webhook watcher (new Huge / Titanic / Gargantuan in inventory)
task.spawn(function()
    local seen = {}
    local firstScan = true
    while task.wait(5) do
        if not alive() then break end
        pcall(function()
            local d = getSave()
            if not (d and d.Inventory and d.Inventory.Pet) then return end
            local found = {}
            for uid, p in pairs(d.Inventory.Pet) do
                if type(p) == "table" and seen[uid] == nil then
                    seen[uid] = true
                    if not firstScan then
                        local id = tostring(p.id)
                        local kind = nil
                        if string.find(id, "^Huge ") then kind = "Huge"
                        elseif string.find(id, "^Titanic ") then kind = "Titanic"
                        elseif string.find(id, "^Gargantuan ") then kind = "Gargantuan" end
                        if kind then table.insert(found, {kind = kind, id = id}) end
                    end
                end
            end
            firstScan = false
            for _, f in ipairs(found) do
                local url = f.kind == "Huge" and Config.Webhook.HugeWebhookURL or (f.kind == "Titanic" and Config.Webhook.TitanicWebhookURL or Config.Webhook.GargantuanWebhookURL)
                sendWebhook(url, f.kind .. "!", player.Name .. " hatched " .. f.id, {{ name = f.kind, value = f.id, inline = false }})
            end
        end)
    end
end)

-- ================= POPUP CLICKER (rankup / mastery / pick 2 pets) =================
local function KaitunClicker()
    pcall(function()
        local center = HUD.AbsolutePosition + (HUD.AbsoluteSize * 0.5)
        vim:SendMouseButtonEvent(center.X, center.Y, 0, true, game, 1); task.wait(0.05); vim:SendMouseButtonEvent(center.X, center.Y, 0, false, game, 1)
    end)
end

task.spawn(function()
    while task.wait(0.5) do
        if not alive() then break end
        pcall(function()
            for _, g in ipairs(player.PlayerGui:GetChildren()) do
                if g:IsA("ScreenGui") and g.Enabled then
                    local n = string.lower(g.Name)
                    if string.find(n, "rankup") or string.find(n, "masteryperk") or string.find(n, "levelup") or string.find(n, "newperk") then
                        local cam = Workspace.CurrentCamera
                        if cam then
                            local cx = cam.ViewportSize.X * 0.5
                            local cy = cam.ViewportSize.Y * 0.5
                            for i = 1, 3 do
                                pcall(function() VirtualUser:ClickButton1(Vector2.new(cx, cy)) end)
                                pcall(function() vim:SendMouseButtonEvent(cx, cy, 0, true, game, 1) end)
                                task.wait(0.1)
                                pcall(function() vim:SendMouseButtonEvent(cx, cy, 0, false, game, 1) end)
                                task.wait(0.1)
                            end
                        end
                    end
                end
            end
        end)
        -- "pick 2 pets" rank popup
        pcall(function()
            for _, gui in ipairs(player.PlayerGui:GetChildren()) do
                if gui:IsA("ScreenGui") and gui.Enabled then
                    local isS = false
                    for _, d in ipairs(gui:GetDescendants()) do if d:IsA("TextLabel") and string.find(string.lower(d.Text), "pick 2 pets") then isS = true; break end end
                    if isS then
                        local pB, oB = {}, nil
                        for _, d in ipairs(gui:GetDescendants()) do
                            if d:IsA("GuiButton") and d.Visible and d.AbsoluteSize.X > 30 then
                                local isO = false
                                if d:IsA("TextButton") and string.find(string.lower(d.Text), "ok") then isO = true end
                                for _, c in ipairs(d:GetDescendants()) do if c:IsA("TextLabel") and string.find(string.lower(c.Text), "ok") then isO = true; break end end
                                if isO then oB = d else
                                    local isC = false
                                    if d:IsA("TextButton") and (string.lower(d.Text) == "x" or string.find(string.lower(d.Text), "close")) then isC = true end
                                    if not isC then table.insert(pB, d) end
                                end
                            end
                        end
                        table.sort(pB, function(a, b) return a.AbsolutePosition.X < b.AbsolutePosition.X end)
                        if #pB >= 2 then for i = 1, 2 do KaitunClicker(); task.wait(0.3) end end
                        if oB then task.wait(0.5); KaitunClicker() end
                        break
                    end
                end
            end
        end)
    end
end)

-- ================= AUTO RANK LOOP =================
local lastRankClaim, lastItemUse = 0, 0
local globalIgnoredQuests = {}
local rankFruitList = {"Rainbow Fruit", "Watermelon", "Pineapple", "Orange", "Banana", "Apple"}
local currentRankFruitIndex = 1
local lastRankFruitProgress = -1

local function fastRankSpeed()
    return math.clamp(tonumber(Config.AutoRank.FastRank) or 5, 1, 10)
end
local function rankTickWait()
    return 0.55 - (fastRankSpeed() - 1) * 0.05
end
local function claimInterval()
    return math.max(2.5, 17 - fastRankSpeed() * 1.4)
end

local function getLiveUIDFromBest(cat, tNum)
    local d = getSave()
    if d and d.Inventory and d.Inventory[cat] then
        for uid, item in pairs(d.Inventory[cat]) do
            if (tonumber(item.tn) or 1) == tonumber(tNum) and (tonumber(item._am) or 1) >= 1 then return uid end
        end
    end
    return nil
end

local function doPotionQuest(q, text)
    local raw = string.match(text, "tier%s+([ivx%d]+)")
    local tNum = tonumber(raw) or ROMAN_MAP[raw] or 1
    local u = getLiveUIDFromBest("Potion", tNum)
    if u then
        for i = 1, q.remaining do
            pcall(function() remote("Potions: Consume"):FireServer(u, 1) end)
            task.wait(0.08)
        end
        lastItemUse = tick()
        return true
    end
    return false
end

task.spawn(function()
    while task.wait(rankTickWait()) do
        if not alive() then break end
        if not Config.AutoRank.Enable then
            getgenv().ArmyGG_Status = "Auto Rank OFF"
        elseif not isAreaUnlocked(41) then
            getgenv().ArmyGG_Status = "need area 41"
        else
            pcall(function()
                if tick() - lastRankClaim >= claimInterval() then
                    lastRankClaim = tick()
                    task.spawn(function()
                        local e = remote("Ranks_ClaimReward")
                        if e then for i = 1, 99 do pcall(function() e:FireServer(i) end) task.wait(0.02) end end
                    end)
                end

                local qs = GetActiveRankQuests()
                local tq = nil
                local function skip(raw) if raw then globalIgnoredQuests[raw] = tick() + 60 end end
                local RQ = Config.RankQuests

                for _, q in ipairs(qs) do
                    if not (globalIgnoredQuests[q.raw] and tick() < globalIgnoredQuests[q.raw]) then
                        local text = q.txt
                        local matched = false
                        local status = nil

                        -- 1. LEGENDARY
                        if RQ.Legendary and string.find(text, "legendary") then
                            getgenv().DoingLegendaryQuest = true
                            local be = getBestEggNameForPlayer()
                            if be then
                                local tE = be; local bI = 0
                                for i, e in ipairs(GLOBAL_EGG_DATA) do if e.name == be then bI = i; break end end
                                local off = getgenv().LegendaryEggOffset or 1
                                tE = (bI > off) and GLOBAL_EGG_DATA[bI - off].name or GLOBAL_EGG_DATA[1].name
                                local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
                                local n = getgenv().EggNameToNumber[tE]; local cN = n and (tostring(n) .. " - Egg Capsule") or ""; local cap = nil
                                local t = Workspace:FindFirstChild("__THINGS")
                                if t then local pId = game.PlaceId if pId == 17503543197 then cap = t:FindFirstChild("Eggs") and t.Eggs:FindFirstChild(cN, true) end if not cap then cap = t:FindFirstChild("ZoneEggs") and t.ZoneEggs:FindFirstChild(cN, true) end if not cap then cap = t:FindFirstChild("Eggs") and t.Eggs:FindFirstChild(cN, true) end end
                                if hrp and cap and (hrp.Position - cap:GetPivot().Position).Magnitude > 50 then getgenv().ArmyGG_MachineBusy = true; teleportToEgg(tE); task.wait(0.5); getgenv().ArmyGG_MachineBusy = false end
                                task.spawn(function() pcall(function() remote("Eggs_RequestPurchase"):InvokeServer(tE, getMaxHatchAmount()) end) end)
                                task.wait(0.08)
                                status = "Legendary: " .. tE
                            else skip(q.raw) end
                            matched = true

                        -- 2. HATCH
                        elseif RQ.Hatch and string.find(text, "hatch") and not string.find(text, "legendary") then
                            local be = getBestEggNameForPlayer()
                            if be then
                                if getCurrentAreaNumber() ~= getHighestUnlockedZoneNumAndInst() and not getgenv().DoingLegendaryQuest then getgenv().ArmyGG_MachineBusy = true; forceTeleportToBestZone(); task.wait(0.5); getgenv().ArmyGG_MachineBusy = false end
                                task.spawn(function() pcall(function() remote("Eggs_RequestPurchase"):InvokeServer(be, getMaxHatchAmount()) end) end)
                                task.wait(0.08)
                                status = "Hatch: " .. be
                            else skip(q.raw) end
                            matched = true

                        -- 3. DRINK POTION
                        elseif RQ.Potion and (string.find(text, "drink") or string.find(text, "use")) and string.find(text, "potion") then
                            if tick() - lastItemUse >= 0.6 then
                                if doPotionQuest(q, text) then status = "Potion quest" else skip(q.raw) end
                            end
                            matched = true

                        -- 4. UNLOCK AREA
                        elseif RQ.Area and (string.find(text, "unlock") or string.find(text, "reach")) and string.find(text, "area") then
                            local ca = getCurrentAreaNumber()
                            for _, z in ipairs(getAllZoneInstances()) do
                                if tonumber(string.match(z.Name, "^(%d+)")) == ca + 1 then
                                    local cl = string.match(z.Name, "%d+%s*|%s*(.+)") or z.Name
                                    if cl then pcall(function() remote("Zones_RequestPurchase"):InvokeServer(cl) end); task.wait(0.5); forceTeleportToBestZone() end
                                    break
                                end
                            end
                            status = "Unlock area"
                            matched = true

                        -- 5. UPGRADE POTION
                        elseif RQ.UpPotion and ((string.find(text, "potion") and string.find(text, "upgrade")) or (string.find(text, "collect") and string.find(text, "potion"))) and isAreaUnlocked(13) then
                            local rawT = string.match(text, "tier%s+([ivx%d]+)")
                            local r = getBulkUpgradableItems("Potion", q.remaining, tonumber(rawT) or ROMAN_MAP[rawT])
                            if r and #r > 0 then
                                getgenv().IsDoingSpecificQuest = true
                                if useSC() then for _, rq in ipairs(r) do safeMachineFire("UpgradePotionsMachine", "UpgradePotionsMachine_Activate", rq.uid, rq.crafts); task.wait(0.15) end
                                else performMachineAction(function() for _, rq in ipairs(r) do safeMachineFire("UpgradePotionsMachine", "UpgradePotionsMachine_Activate", rq.uid, rq.crafts); task.wait(0.15) end end, 13, "UpgradePotionsMachine") end
                                getgenv().IsDoingSpecificQuest = false
                                skip(q.raw)
                                status = "Upgrade potions"
                            else skip(q.raw) end
                            matched = true

                        -- 6. UPGRADE ENCHANT
                        elseif RQ.UpEnchant and ((string.find(text, "enchant") and string.find(text, "upgrade")) or (string.find(text, "collect") and string.find(text, "enchant"))) and isAreaUnlocked(16) then
                            local rawT = string.match(text, "tier%s+([ivx%d]+)")
                            local r = getBulkUpgradableItems("Enchant", q.remaining, tonumber(rawT) or ROMAN_MAP[rawT])
                            if r and #r > 0 then
                                getgenv().IsDoingSpecificQuest = true
                                if useSC() then for _, rq in ipairs(r) do safeMachineFire("UpgradeEnchantsMachine", "UpgradeEnchantsMachine_Activate", rq.uid, rq.crafts); task.wait(0.15) end
                                else performMachineAction(function() for _, rq in ipairs(r) do safeMachineFire("UpgradeEnchantsMachine", "UpgradeEnchantsMachine_Activate", rq.uid, rq.crafts); task.wait(0.15) end end, 16, "UpgradeEnchantsMachine") end
                                getgenv().IsDoingSpecificQuest = false
                                skip(q.raw)
                                status = "Upgrade enchants"
                            else skip(q.raw) end
                            matched = true

                        -- 7. GOLDEN PETS
                        elseif RQ.Gold and string.find(text, "golden") and isAreaUnlocked(31) then
                            local be = getBestEggNameForPlayer(); local vP = be and getPetsFromEgg(be) or {}; local nP, tC = {}, 0
                            local d = getSave()
                            if d and d.Inventory and d.Inventory.Pet then
                                for u, pd in pairs(d.Inventory.Pet) do
                                    if not pd.l and not pd.locked and not pd.lk and (tonumber(pd.pt) or 0) == 0 then
                                        local id = tostring(pd.id); local iM = false
                                        for vp, _ in pairs(vP) do if id == vp or string.find(id, vp) or string.find(vp, id) then iM = true; break end end
                                        if iM then local cr = math.floor((tonumber(pd._am) or 1) / 10); if cr > 0 then table.insert(nP, {uid = u, crafts = cr}); tC = tC + cr end end
                                    end
                                end
                            end
                            if tC > 0 then
                                local cQ, cR = {}, q.remaining; table.sort(nP, function(a, b) return a.crafts > b.crafts end)
                                for _, it in ipairs(nP) do if cR > 0 then local tc = math.min(it.crafts, cR); table.insert(cQ, {uid = it.uid, amt = tc}); cR = cR - tc end end
                                if #cQ > 0 then
                                    getgenv().IsDoingSpecificQuest = true
                                    if useSC() then for _, rq in ipairs(cQ) do safeMachineFire("GoldMachine", "GoldMachine_Activate", rq.uid, rq.amt); task.wait(0.15) end
                                    else performMachineAction(function() for _, rq in ipairs(cQ) do safeMachineFire("GoldMachine", "GoldMachine_Activate", rq.uid, rq.amt); task.wait(0.15) end end, 31, "GoldMachine") end
                                    getgenv().IsDoingSpecificQuest = false
                                end
                            end
                            if tC < q.remaining and be then
                                if getCurrentAreaNumber() ~= getHighestUnlockedZoneNumAndInst() then getgenv().ArmyGG_MachineBusy = true; forceTeleportToBestZone(); task.wait(0.5); getgenv().ArmyGG_MachineBusy = false end
                                task.spawn(function() pcall(function() remote("Eggs_RequestPurchase"):InvokeServer(be, getMaxHatchAmount()) end) end)
                                task.wait(0.08)
                            end
                            status = "Golden pets"
                            matched = true

                        -- 8. RAINBOW PETS
                        elseif RQ.Rainbow and string.find(text, "rainbow") and isAreaUnlocked(41) then
                            local be = getBestEggNameForPlayer(); local vP = be and getPetsFromEgg(be) or {}; local nP, gP, tC, tR = {}, {}, 0, 0
                            local d = getSave()
                            if d and d.Inventory and d.Inventory.Pet then
                                for u, pd in pairs(d.Inventory.Pet) do
                                    if not pd.l and not pd.locked and not pd.lk then
                                        local pt = tonumber(pd.pt) or 0
                                        if pt == 0 or pt == 1 then
                                            local id = tostring(pd.id); local iM = false
                                            for vp, _ in pairs(vP) do if id == vp or string.find(id, vp) or string.find(vp, id) then iM = true; break end end
                                            if iM then
                                                local cr = math.floor((tonumber(pd._am) or 1) / 10)
                                                if cr > 0 then if pt == 0 then table.insert(nP, {uid = u, crafts = cr}); tC = tC + cr elseif pt == 1 then table.insert(gP, {uid = u, crafts = cr}); tR = tR + cr end end
                                            end
                                        end
                                    end
                                end
                            end
                            local uSC = useSC()
                            if tR > 0 then
                                local cQ, cR = {}, q.remaining; table.sort(gP, function(a, b) return a.crafts > b.crafts end)
                                for _, it in ipairs(gP) do if cR > 0 then local tc = math.min(it.crafts, cR); table.insert(cQ, {uid = it.uid, amt = tc}); cR = cR - tc end end
                                if #cQ > 0 then
                                    getgenv().IsDoingSpecificQuest = true
                                    if uSC then for _, rq in ipairs(cQ) do safeMachineFire("RainbowMachine", "RainbowMachine_Activate", rq.uid, rq.amt); task.wait(0.15) end
                                    else performMachineAction(function() for _, rq in ipairs(cQ) do safeMachineFire("RainbowMachine", "RainbowMachine_Activate", rq.uid, rq.amt); task.wait(0.15) end end, 41, "RainbowMachine") end
                                    getgenv().IsDoingSpecificQuest = false
                                end
                            end
                            if tR < q.remaining then
                                if tC > 0 then
                                    local mG = (q.remaining - tR) * 10; local cQ, cR = {}, mG; table.sort(nP, function(a, b) return a.crafts > b.crafts end)
                                    for _, it in ipairs(nP) do if cR > 0 then local tc = math.min(it.crafts, cR); table.insert(cQ, {uid = it.uid, amt = tc}); cR = cR - tc end end
                                    if #cQ > 0 then
                                        getgenv().IsDoingSpecificQuest = true
                                        if uSC then for _, rq in ipairs(cQ) do safeMachineFire("GoldMachine", "GoldMachine_Activate", rq.uid, rq.amt); task.wait(0.15) end
                                        else performMachineAction(function() for _, rq in ipairs(cQ) do safeMachineFire("GoldMachine", "GoldMachine_Activate", rq.uid, rq.amt); task.wait(0.15) end end, 31, "GoldMachine") end
                                        getgenv().IsDoingSpecificQuest = false
                                    end
                                end
                                if (tR * 10 + tC) < (q.remaining * 10) and be then
                                    if getCurrentAreaNumber() ~= getHighestUnlockedZoneNumAndInst() then getgenv().ArmyGG_MachineBusy = true; forceTeleportToBestZone(); task.wait(0.5); getgenv().ArmyGG_MachineBusy = false end
                                    task.spawn(function() pcall(function() remote("Eggs_RequestPurchase"):InvokeServer(be, getMaxHatchAmount()) end) end)
                                    task.wait(0.08)
                                end
                            end
                            status = "Rainbow pets"
                            matched = true

                        -- 9. FLAG
                        elseif RQ.Flag and string.find(text, "flag") then
                            if tick() - lastItemUse >= 0.5 then
                                local fL = {"Fortune Flag", "Strength Flag", "Magnet Flag", "Coins Flag", "Hasty Flag", "Diamonds Flag", "Rainbow Flag", "Shiny Flag"}
                                local fn = false
                                for _, f in ipairs(fL) do local u = getMiscItemUID(f, false); if u then pcall(function() remote("FlexibleFlags_Consume"):FireServer(f, u) end); lastItemUse = tick(); fn = true; break end end
                                if not fn then skip(q.raw) else status = "Flag" end
                            end
                            matched = true

                        -- 10. FRUIT
                        elseif RQ.Fruit and string.find(text, "fruit") then
                            if tick() - lastItemUse >= 0.5 then
                                if lastRankFruitProgress ~= -1 and q.prog == lastRankFruitProgress then currentRankFruitIndex = currentRankFruitIndex + 1; if currentRankFruitIndex > #rankFruitList then currentRankFruitIndex = 1 end end
                                local fU = rankFruitList[currentRankFruitIndex]
                                local u = getMiscItemUID(fU, false) or getMiscItemUID(fU == "Rainbow Fruit" and "Rainbow" or fU:gsub(" ", ""), false)
                                if u then pcall(function() remote("Fruits: Consume"):FireServer(u, 1) end); lastItemUse = tick(); lastRankFruitProgress = q.prog; status = "Fruit: " .. fU else skip(q.raw) end
                            end
                            matched = true

                        -- 11. COMET
                        elseif RQ.Comet and string.find(text, "comet") then
                            if tick() - lastItemUse >= 0.5 then
                                local u = getMiscItemUID("Comet", false)
                                if u then for i = 1, math.min(q.remaining, 20) do pcall(function() remote("Comet_Spawn"):InvokeServer(u) end); task.wait(0.08) end lastItemUse = tick(); status = "Comet" else skip(q.raw) end
                            end
                            matched = true

                        -- 12. COIN JAR
                        elseif RQ.Jar and string.find(text, "coin") and string.find(text, "jar") then
                            if tick() - lastItemUse >= 0.5 then
                                local u = nil
                                for _, i in ipairs({"Basic Coin Jar", "CoinJar", "Coin Jar", "Jar"}) do u = getMiscItemUID(i, false); if u then break end end
                                if u then pcall(function() remote("CoinJar_Spawn"):InvokeServer(u) end); lastItemUse = tick(); status = "Coin jar" else skip(q.raw) end
                            end
                            matched = true

                        -- 13. PINATA
                        elseif RQ.Pinata and string.find(text, "pinata") then
                            if tick() - lastItemUse >= 0.5 then
                                local u = nil
                                for _, i in ipairs({"Mini Pinata", "MiniPinata"}) do u = getMiscItemUID(i, false); if u then break end end
                                if u then pcall(function() remote("MiniPinata_Consume"):InvokeServer(u) end); lastItemUse = tick(); status = "Pinata" else skip(q.raw) end
                            end
                            matched = true

                        -- 14. LUCKY BLOCK
                        elseif RQ.Lucky and string.find(text, "lucky") and string.find(text, "block") then
                            if tick() - lastItemUse >= 0.5 then
                                local u = nil
                                for _, i in ipairs({"Mini Lucky Block", "MiniLuckyBlock"}) do u = getMiscItemUID(i, false); if u then break end end
                                if u then pcall(function() remote("MiniLuckyBlock_Consume"):InvokeServer(u) end); lastItemUse = tick(); status = "Lucky block" else skip(q.raw) end
                            end
                            matched = true
                        end

                        if matched then
                            tq = q
                            getgenv().ArmyGG_Status = status or "working"
                            break
                        end
                    end
                end

                if not tq then
                    getgenv().ArmyGG_Status = "no quest to do"
                    if getgenv().DoingLegendaryQuest then
                        getgenv().DoingLegendaryQuest = false
                        getgenv().ArmyGG_MachineBusy = true
                        forceTeleportToBestZone()
                        task.wait(0.5)
                        getgenv().ArmyGG_MachineBusy = false
                    end
                end
            end)
        end
    end
end)


-- ================= EXTRAS: ENCHANTS =================
task.spawn(function()
    while task.wait(2) do
        if not alive() then break end
        local list = Config.Enchants
        if type(list) == "table" and #list > 0 then
            pcall(function()
                local pRank, eq, ml = getRank(), getEquippedEnchants(), getEnchantMasteryLvl()
                local mt = ml and (ml >= 70 and 10 or (ml >= 60 and 9 or (ml >= 50 and 8 or 7))) or 99
                local d = getSave(); if not d then return end
                local evt = remote("Enchants_Equip"); local clear = remote("Enchants_ClearSlot")
                if not (evt and clear) then return end
                for slot = 1, #list do
                    local reqRank = (slot == 1 and 1) or (slot == 2 and 3) or (slot == 3 and 5) or (slot == 4 and 8) or (slot == 5 and 11) or (slot == 6 and 20) or 99
                    local target = list[slot]
                    if type(target) == "string" and target ~= "" and (slot > 6 or (pRank or 1) >= reqRank) then
                        if not eq[slot] or eq[slot].name ~= target then
                            local bUid, bTier = nil, 0
                            if d.Inventory and d.Inventory.Enchant then
                                for uid, item in pairs(d.Inventory.Enchant) do
                                    if tostring(item.id) == target then
                                        local t = tonumber(item.tn)
                                        if t then if t <= mt and t > bTier then bTier = t; bUid = uid end else bUid = uid; break end
                                    end
                                end
                            end
                            if bUid then
                                pcall(function() clear:FireServer(slot) end); task.wait(0.1)
                                pcall(function() evt:FireServer(bUid) end); task.wait(0.1)
                            end
                        end
                    end
                end
            end)
        end
    end
end)

-- ================= EXTRAS: AUTO OPEN GIFTS / BUNDLES =================
task.spawn(function()
    while task.wait(0.7) do
        if not alive() then break end
        local list = Config.AutoOpen
        if type(list) == "table" and #list > 0 then
            local r = remote("GiftBag_Open")
            if r then
                for _, name in ipairs(list) do
                    local uid = findItemAny(name)
                    if uid then
                        pcall(function() r:InvokeServer(name, 100) end)
                        task.wait(0.2)
                    end
                end
            end
        end
    end
end)

-- ================= EXTRAS: LOOTBOX =================
task.spawn(function()
    while task.wait(1) do
        if not alive() then break end
        local list = Config.Lootbox
        if type(list) == "table" and #list > 0 then
            local r = remote("Lootbox_RequestOpen")
            if r then
                for _, name in ipairs(list) do
                    local uid = findItemAny(name)
                    if uid then
                        pcall(function() callAny(r, uid, 1) end)
                        task.wait(0.25)
                    end
                end
            end
        end
    end
end)

-- ================= EXTRAS: POTIONS (best tier) =================
local POTION_ALIAS = { Lucky = "Lucky Eggs", ["Lucky Eggs"] = "Lucky Eggs", Walkspeed = "Speed", Speed = "Speed" }
task.spawn(function()
    local cooldowns = {}
    while task.wait(3) do
        if not alive() then break end
        local list = Config.Potions
        if type(list) == "table" and #list > 0 then
            pcall(function()
                local d = getSave(); if not (d and d.Inventory and d.Inventory.Potion) then return end
                local active = getActivePotionIds()
                local r = remote("Potions: Consume"); if not r then return end
                for _, cfgName in ipairs(list) do
                    local id = POTION_ALIAS[cfgName] or cfgName
                    if not active[id] and not active[cfgName] and (cooldowns[id] or 0) <= tick() then
                        local bestUid, bestTier = nil, -1
                        for uid, item in pairs(d.Inventory.Potion) do
                            if tostring(item.id) == id and (tonumber(item._am) or 1) >= 1 then
                                local t = tonumber(item.tn) or 1
                                if t > bestTier then bestTier = t; bestUid = uid end
                            end
                        end
                        if bestUid then
                            pcall(function() r:FireServer(bestUid, 1) end)
                            cooldowns[id] = tick() + 90
                            task.wait(0.2)
                        end
                    end
                end
            end)
        end
    end
end)

-- ================= EXTRAS: ULTRA MASTERY POTION =================
task.spawn(function()
    local nextAt = 0
    while task.wait(5) do
        if not alive() then break end
        local want = tostring(Config.UltraMasteryPot or "")
        if want ~= "" and tick() >= nextAt then
            pcall(function()
                local d = getSave(); if not (d and d.Inventory) then return end
                local r = remote("Potions: Consume"); if not r then return end
                local foundUid = nil
                for _, inv in pairs(d.Inventory) do
                    if type(inv) == "table" then
                        for uid, it in pairs(inv) do
                            if type(it) == "table" and it.id and string.find(tostring(it.id), "Ultra Mastery") then foundUid = uid; break end
                        end
                    end
                    if foundUid then break end
                end
                if foundUid then r:FireServer(foundUid, 1); nextAt = tick() + 600 end
            end)
        end
    end
end)

-- ================= EXTRAS: CONSUME FLAGS =================
task.spawn(function()
    local nextAt = {}
    while task.wait(1) do
        if not alive() then break end
        local list = Config.ConsumeFlag
        if type(list) == "table" and #list > 0 then
            local r = remote("FlexibleFlags_Consume")
            if r then
                for _, flagName in ipairs(list) do
                    if (nextAt[flagName] or 0) <= tick() then
                        local u = getMiscItemUID(flagName, false)
                        if u then pcall(function() r:InvokeServer(flagName, u) end); nextAt[flagName] = tick() + 25; task.wait(0.25) end
                    end
                end
            end
        end
    end
end)

-- ================= EXTRAS: SPRINKLER =================
task.spawn(function()
    while task.wait(15) do
        if not alive() then break end
        if Config.UseSprinkler then
            pcall(function()
                local r = remote("Farming_PlaceSprinkler"); if not r then return end
                local uid = findItemAny("Farming Sprinkler 3") or findItemAny("Farming Sprinkler 2") or findItemAny("Farming Sprinkler 1") or findItemAny("Farming Sprinkler III") or findItemAny("Farming Sprinkler II") or findItemAny("Farming Sprinkler I")
                if uid then callAny(r, uid) end
            end)
        end
    end
end)

-- ================= EXTRAS: PARTY BOX =================
task.spawn(function()
    local nextAt = 0
    while task.wait(2) do
        if not alive() then break end
        if Config.AutoUsePartyBox and tick() >= nextAt then
            pcall(function()
                local r = remote("PartyBox_Consume"); if not r then return end
                local uid = findItemAny("Party Box")
                if uid then callAny(r, uid); nextAt = tick() + 30 end
            end)
        end
    end
end)

-- ================= EXTRAS: BUY UPGRADES (RNG / generic) =================
local upgradeCandidates = nil
local function discoverUpgrades()
    local out, seen = {}, {}
    local function scanContainer(cont, depth)
        if not cont or depth > 2 then return end
        for _, m in ipairs(cont:GetChildren()) do
            local nm = string.lower(m.Name)
            if m:IsA("ModuleScript") and string.find(nm, "upgrade") then
                local ok, d = pcall(require, m)
                if ok and type(d) == "table" then
                    for k, v in pairs(d) do
                        if type(v) == "table" then
                            local cost = tonumber(v.Cost or v.Price or v.PriceCoins or v.CoinCost or v.CostCoins or v.CostRngCoins or v.RngCoins)
                            if cost and type(k) == "string" and not seen[k] then seen[k] = true; table.insert(out, {name = k, cost = cost}) end
                        elseif type(v) == "number" and type(k) == "string" and not seen[k] then
                            seen[k] = true; table.insert(out, {name = k, cost = v})
                        end
                    end
                end
            elseif depth < 2 and #m:GetChildren() > 0 then
                scanContainer(m, depth + 1)
            end
        end
    end
    pcall(function() scanContainer(LibraryFolder, 0) end)
    pcall(function() scanContainer(RS:FindFirstChild("__DIRECTORY"), 0) end)
    table.sort(out, function(a, b) return a.cost < b.cost end)
    return out
end

local EventUpgradeCmds = req("EventUpgradeCmds") or req("UpgradeCmds")
task.spawn(function()
    while task.wait(4) do
        if not alive() then break end
        if Config.BuyUpgrades.Enabled then
            pcall(function()
                local r = remote("Rng_PurchaseUpgrade_V3") or remote("Rng_PurchaseUpgrade_V2") or remote("Rng_PurchaseUpgrade") or remote("Upgrades_Purchase")
                if not upgradeCandidates or #upgradeCandidates == 0 then upgradeCandidates = discoverUpgrades() end
                local maxCost = tonumber(Config.BuyUpgrades.MaxCosts) or 0
                for _, u in ipairs(upgradeCandidates or {}) do
                    if u.cost > 0 and u.cost <= maxCost then
                        if EventUpgradeCmds and type(EventUpgradeCmds.Purchase) == "function" then
                            pcall(EventUpgradeCmds.Purchase, u.name)
                        end
                        if r then pcall(function() callAny(r, u.name) end) end
                        task.wait(0.2)
                    end
                end
            end)
        end
    end
end)

-- ================= EXTRAS: TIME TRIALS =================
task.spawn(function()
    while task.wait(10) do
        if not alive() then break end
        if Config.TimeTrials.Enable then
            pcall(function()
                for _, c in ipairs(Config.TimeTrials.OpenChests or {}) do
                    local n = tonumber(c)
                    if n and n >= 1 and n <= 3 then
                        local r = remote("TimeTrial_Chest" .. tostring(n))
                        if r then pcall(function() callAny(r) end) end
                        task.wait(0.2)
                    end
                end
            end)
        end
    end
end)

-- ================= EXTRAS: AUTO MAIL =================
task.spawn(function()
    while task.wait(10) do
        if not alive() then break end
        if Config.AutoMail.Enable and type(Config.AutoMail.User) == "table" and type(Config.AutoMail.Items) == "table" then
            pcall(function()
                local mail = remote("Mailbox: Send"); if not mail then return end
                local d = getSave(); if not (d and d.Inventory) then return end
                for _, user in ipairs(Config.AutoMail.User) do
                    if tostring(user) ~= "" then
                        for name, spec in pairs(Config.AutoMail.Items) do
                            if type(spec) == "table" then
                                local amt = tonumber(spec.Amount or spec.amount or 1) or 1
                                local class = spec.Class or spec.class
                                local uid = nil
                                if class and d.Inventory[class] then
                                    for u, it in pairs(d.Inventory[class]) do
                                        if tostring(it.id) == tostring(name) and (tonumber(it._am) or 1) >= amt then uid = u; break end
                                    end
                                elseif d.Inventory.Misc then
                                    for u, it in pairs(d.Inventory.Misc) do
                                        if tostring(it.id) == tostring(name) and (tonumber(it._am) or 1) >= amt then uid = u; break end
                                    end
                                end
                                if uid then pcall(function() callAny(mail, user, uid, amt) end); task.wait(0.3) end
                            end
                        end
                    end
                end
            end)
        end
    end
end)

-- ================= FPS CAP + START =================
pcall(function()
    if type(setfpscap) == "function" then setfpscap(math.clamp(tonumber(Config.FPSCap) or 60, 15, 240)) end
end)

getgenv().ArmyGG_IsRunning = true
getgenv().ArmyGG_Status = Config.AutoRank.Enable and "starting" or "Auto Rank OFF"
refreshUI()
pcall(function() if type(notify) == "function" then notify("armygg | Auto Rank loaded", "Made By armygg") end end)
print("[armygg] Auto Rank loaded - Made By armygg")
