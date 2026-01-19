local State = {
    vehicles = {},
    vehicleIndex = {},
    currentVehicle = nil,
    cacheLifetime = 60000
}

local lastCleanup = 0

local function makeStateEntry(vehicleNetId, setup)
    return {
        netId = vehicleNetId,
        setup = setup,
        status = {
            state = VES.States.Idle,
            current = nil,
            queue = {},
            controller = nil,
            timestamp = GetGameTimer()
        },
        monitors = {},
        audio = {
            handle = nil,
            position = nil,
            lastUpdate = 0
        }
    }
end

function State:Ensure(vehicleNetId, setup)
    if not vehicleNetId then return nil end
    if not self.vehicles[vehicleNetId] then
        self.vehicles[vehicleNetId] = makeStateEntry(vehicleNetId, setup)
    else
        if setup then
            self.vehicles[vehicleNetId].setup = setup
        end
    end
    self.vehicleIndex[vehicleNetId] = GetGameTimer()
    return self.vehicles[vehicleNetId]
end

function State:Get(vehicleNetId)
    return self.vehicles[vehicleNetId]
end

function State:SetCurrent(vehicleNetId)
    self.currentVehicle = vehicleNetId
end

function State:GetCurrent()
    return self.currentVehicle and self.vehicles[self.currentVehicle] or nil
end

function State:UpdateStatus(vehicleNetId, data)
    local entry = self:Ensure(vehicleNetId)
    if not entry then return end
    entry.status = data
    entry.status.timestamp = GetGameTimer()
    TriggerEvent('ves:client:stateUpdated', vehicleNetId, data)
end

function State:UpdateQueue(vehicleNetId, queue)
    local entry = self:Ensure(vehicleNetId)
    if not entry then return end
    entry.status.queue = queue
    entry.status.timestamp = GetGameTimer()
end

function State:SetController(vehicleNetId, controller)
    local entry = self:Ensure(vehicleNetId)
    if not entry then return end
    entry.status.controller = controller
    entry.status.timestamp = GetGameTimer()
end

function State:Cleanup()
    local now = GetGameTimer()
    if now - lastCleanup < self.cacheLifetime then return end
    lastCleanup = now
    local threshold = now - self.cacheLifetime
    for netId, timestamp in pairs(self.vehicleIndex) do
        if timestamp < threshold then
            self.vehicles[netId] = nil
            self.vehicleIndex[netId] = nil
        end
    end
end

function State:GetAll()
    return self.vehicles
end

VES.ClientState = State

return State