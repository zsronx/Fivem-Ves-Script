local Utils = {}

function Utils.Debug(...)
    if not Config.Debug then return end
    print(VES.LogPrefix, ...)
end

function Utils.Notify(source, message, messageType)
    messageType = messageType or 'inform'
    TriggerClientEvent(VES.Events.client.notify, source, {
        type = messageType,
        description = message
    })
end

function Utils.GetVehicleNetId(entity)
    if not entity or entity == 0 then return nil end
    if not DoesEntityExist(entity) then return nil end
    return NetworkGetNetworkIdFromEntity(entity)
end

function Utils.ParseYouTubeURL(url)
    if not url then return nil end
    
    local videoId = url:match("youtube%.com/watch%?v=([a-zA-Z0-9_-]+)")
    if videoId then return videoId end
    
    videoId = url:match("youtu%.be/([a-zA-Z0-9_-]+)")
    if videoId then return videoId end
    
    videoId = url:match("youtube%.com/embed/([a-zA-Z0-9_-]+)")
    if videoId then return videoId end
    
    videoId = url:match("youtube%.com/shorts/([a-zA-Z0-9_-]+)")
    if videoId then return videoId end
    
    return nil
end

function Utils.FetchYouTubeMetadata(url, callback)
    local videoId = Utils.ParseYouTubeURL(url)
    if not videoId then
        callback(nil)
        return
    end
    
    local oembedUrl = ('https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v=%s&format=json'):format(videoId)
    
    PerformHttpRequest(oembedUrl, function(statusCode, response, headers)
        if statusCode == 200 and response then
            local success, data = pcall(json.decode, response)
            if success and data then
                local metadata = {
                    title = data.title or url,
                    author = data.author_name or 'Unknown',
                    thumbnail = data.thumbnail_url,
                    videoId = videoId
                }
                callback(metadata)
                return
            end
        end
        
        callback({
            title = url,
            author = 'Unknown',
            videoId = videoId
        })
    end, 'GET', '', {['Content-Type'] = 'application/json'})
end

VES.ServerUtils = Utils
return Utils
