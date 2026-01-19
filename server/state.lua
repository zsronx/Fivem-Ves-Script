local State = {
    vehicles = {},
    listeners = {},
    vehicleUse = {}
}

local function ensureVehicle(netId, setup)
    local entry = State.vehicles[netId]
    if not entry then
        entry = {
            status = {
                state = VES.States.Idle,
                current = nil,
                queue = {},
                controller = nil,
                playback = {
                    position = 0.0,
                    duration = 0.0,
                    started = os.time()
                }
            },
            setup = setup or DefaultVehicleConfig
        }
        State.vehicles[netId] = entry
    else
        if setup then
            entry.setup = setup
        end
    end
    return entry
end

function State:Get(netId)
    return self.vehicles[netId]
end

function State:Ensure(netId, setup)
    return ensureVehicle(netId, setup)
end

function State:UpdateStatus(netId, status)
    local vehicle = ensureVehicle(netId)
    vehicle.status = status
end

function State:UpdateQueue(netId, queue)
    local vehicle = ensureVehicle(netId)
    vehicle.status.queue = queue
end

function State:SetController(netId, source)
    local vehicle = ensureVehicle(netId)
    vehicle.status.controller = source
    self.vehicleUse[netId] = source
end

function State:ReleaseController(netId, source)
    local vehicle = ensureVehicle(netId)
    if vehicle.status.controller == source then
        vehicle.status.controller = nil
    end
    if self.vehicleUse[netId] == source then
        self.vehicleUse[netId] = nil
    end
end

function State:AddListener(netId, source)
    self.listeners[netId] = self.listeners[netId] or {}
    self.listeners[netId][source] = true
end

function State:RemoveListener(netId, source)
    if self.listeners[netId] then
        self.listeners[netId][source] = nil
        if next(self.listeners[netId]) == nil then
            self.listeners[netId] = nil
        end
    end
end

function State:GetListeners(netId)
    return self.listeners[netId] or {}
end

function State:GetController(netId)
    return self.vehicleUse[netId]
end

function State:Remove(netId)
    self.vehicles[netId] = nil
    self.listeners[netId] = nil
    self.vehicleUse[netId] = nil
end

VES.ServerState = State
return State