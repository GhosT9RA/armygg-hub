if not getgenv().KeyPassed then
    return
end

-- [[ AKUMA HUB - WEBHOOK MODULE - STABLE V119 CLEAN ]] --
local HttpService = game:GetService("HttpService")

-- Nhận diện hàm HTTP Request phù hợp với mọi Executor (Wave, Synapse, Fluxus, Delta...)
local requestFunc = (syn and syn.request) or (http and http.request) or http_request or (fluxus and fluxus.request) or request

local Webhook = {}

-- Hàm gửi thông báo linh hoạt
function Webhook.Send(url, pingId, title, desc, fieldsObj)
    if not requestFunc or not url or url == "" then return false end
    
    local contentStr = ""
    if pingId and pingId ~= "" then 
        contentStr = "<@" .. tostring(pingId) .. ">" 
    end
    
    local data = {
        ["content"] = contentStr,
        ["embeds"] = {{
            ["title"] = "🚀 **" .. tostring(title) .. "**",
            ["description"] = "*" .. tostring(desc) .. "*",
            ["type"] = "rich",
            ["color"] = tonumber(0xFFAA00), -- Màu cam vàng giống bản tham khảo
            ["fields"] = fieldsObj or {},
            ["footer"] = { ["text"] = "Akuma Hub | " .. os.date("%H:%M:%S") }
        }}
    }
    
    -- Chạy trong pcall để đảm bảo không bao giờ văng lỗi ra màn hình (Silent Error)
    local success, _ = pcall(function()
        requestFunc({
            Url = url,
            Method = "POST",
            Headers = {["Content-Type"] = "application/json"},
            Body = HttpService:JSONEncode(data)
        })
    end)
    
    return success
end

-- Xuất module ra biến môi trường global
if not getgenv().AkumaHub then 
    getgenv().AkumaHub = {} 
end
getgenv().AkumaHub.Webhook = Webhook

return Webhook