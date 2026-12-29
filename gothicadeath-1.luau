-- gothicadeath | penablox LuaEngine
local WATERMARK_TITLE = "gothdead"
local CROSSHAIR_TITLE = "gothdead"
local CLAN_TAG = "gothica.lua"
local TANK_KEY, RESOLVER_KEY, PEEK_KEY = "F6", "F7", "LeftAlt"

local function log(message)
    local logger = client and client.log
    if logger then
        logger("[gothicadeath] " .. message)
    else
        print("[gothicadeath] " .. message)
    end
end

if not client or not client.set_event_callback then
    log("Load via penablox Settings > Lua scripts (client API missing).")
    return
end
if not menu or not menu.new_tab then
    log("Native menu API missing.")
    return
end

local function positionVector(x, y)
    if vector then
        return vector(x, y)
    end
    return Vector2.new(x, y)
end

local function rgb(r, g, b)
    if color then
        return color(r, g, b)
    end
    return Color3.fromRGB(r, g, b)
end

local settings = {
    antiAim = false,
    profile = 1,
    yaw = 48,
    body = 86,
    respectManual = true,
    motionProfile = true,
    yawCadence = 9,
    airYawScale = 76,
    crouchYawScale = 91,
    ghost = false,
    resolver = false,
    linkRage = false,
    baseChance = 74,
    spreadBoost = 5,
    jumpScout = true,
    jumpChance = 0,
    jumpDamage = 1,
    resolverMode = 1,
    resolveAfter = 1,
    safeAfter = 1,
    safeDuration = 4,
    useSafePoint = true,
    bodyFallback = 3,
    bodyRecovery = true,
    resolverFeedback = false,
    hud = true,
    hudDetail = true,
    crosshair = true,
    clanTag = true,
    peek = false,
    aiPeek = true,
    peekRange = 6,
    peekWait = 450,
    nativePeekHold = true,
    peekDistance = true,
    peekMarker = true,
}

local function hasMethods(api, names)
    if api == nil then
        return false
    end
    for _, name in ipairs(names) do
        if not api[name] then
            return false
        end
    end
    return true
end

local resetAntiAim = aa and (aa.reset or aa.clear)
local hasAntiAim = hasMethods(aa, { "override_yaw_modifier" }) and resetAntiAim ~= nil
local hasBodyYaw = hasMethods(aa, { "override_body_yaw", "override_desync_limits" })
local hasResolver = hasMethods(rage, {
    "is_resolver_enabled", "set_resolver_enabled", "get_resolver_mode", "set_resolver_mode",
})
local hasSafePoint = hasMethods(plist, { "get", "set" })
local hasRage = hasMethods(rage, { "is_enabled", "override_enabled", "get_hitchance", "override_hitchance" })

-- Angle offsets are evaluated by the engine on its simulation ticks.
local profiles = { "TANK", "Pulse", "Flow", "Steps", "Drift", "top set", "Classic", "Timed Sine" }
local tankPresets = {
    { name = "Classic", profile = 7, yaw = 75, body = 86, cadence = 6, air = 93, crouch = 98 },
    { name = "Timed Sine", profile = 8, yaw = 35, body = 86, cadence = 6, air = 100, crouch = 100 },
    { name = "Aggressive Tank", profile = 2, yaw = 75, body = 86, cadence = 7, air = 82, crouch = 94 },
    { name = "Heavy Tank", profile = 1, yaw = 63, body = 86, cadence = 11, air = 78, crouch = 95 },
    { name = "Medium Tank", profile = 4, yaw = 45, body = 65, cadence = 9, air = 76, crouch = 91 },
    { name = "Light Tank", profile = 3, yaw = 28, body = 42, cadence = 12, air = 72, crouch = 86 },
    { name = "Drift Tank", profile = 5, yaw = 53, body = 72, cadence = 11, air = 79, crouch = 92 },
}
local steps = { -0.91, -0.42, 0.02, 0.53, 0.93 }
local seed = math.floor(os.clock() * 1000000) % 65521
local fullTurn = 2 * math.pi
local motionScale = 1
local movementLabel = "—"
local movementStart = 1
local movementTarget = 1
local movementChangedAt = 0

local function movementMultiplier(now)
    local progress = math.clamp((now - movementChangedAt) * 7, 0, 1)
    return movementStart + (movementTarget - movementStart) * progress * progress * (3 - 2 * progress)
end

-- Astral state table: amplitude, ticks per step, waveform, sine amplitude and Hz.
local astralStates={
    Standing={28,2,3,18,2}, Moving={38,1,2,25,3}, Slow={30,2,3,25,3},
    Crouch={22,3,2,25,3}, DuckMove={30,2,2,25,3},
    Air={45,1,0,35,5}, AirDuck={40,1,0,30,5}, Global={34,2,2,25,3}
}
local function sampleMovement()
    if not settings.antiAim then return end
    if not entity or not entity.get_local_player or not entity.get_info then return end
    local player = entity.get_local_player()
    local info = player and entity.get_info(player)
    local multiplier, label = 1, "Standing"
    if not info or not info.is_alive then
        label = "—"
    elseif info.is_in_air or info.state == "Jumping" then
        multiplier, label = settings.airYawScale / 100, "Air"
    elseif info.is_crouching or info.state == "Duck" then
        multiplier, label = settings.crouchYawScale / 100, "Crouch"
    elseif info.state == "Run" then
        multiplier, label = 0.94, "Moving"
    end
    if (settings.profile==6 or settings.profile==8) and info and info.is_alive then
        local state=info.state
        local duck=info.is_crouching or state=="Duck" or state=="Crouching"
        local air=info.is_in_air or state=="Jumping" or state=="InAir"
        local speed=tonumber(info.speed)
        if not speed and movement and movement.get_speed then
            local ok,value=pcall(movement.get_speed,player)
            if ok and type(value)=="number" then speed=value end
        end
        if air then label=duck and "AirDuck" or "Air"
        elseif duck then label=speed and speed>1 and "DuckMove" or "Crouch"
        elseif speed and speed>1 then label=speed<=6 and "Slow" or "Moving"
        elseif state=="Running" then label="Moving" end
        if label~=settings.astralNext then
            settings.astralNext,settings.astralSince=label,os.clock()
        end
        if movementLabel~="—" and not air and os.clock()-settings.astralSince<.045 then label=movementLabel end
    end
    local now = os.clock()
    motionScale = movementMultiplier(now)
    if multiplier ~= movementTarget then
        movementStart, movementTarget, movementChangedAt = motionScale, multiplier, now
    end
    movementLabel = label
end

local function cycleNoise(cycle)
    local hash = (cycle * 139 + seed * 17) % 65521
    return (hash * hash + hash * 73 + 173) % 65521 / 65521
end

local function yawModifier(tick)
    if settings.respectManual and aa.is_manual and aa.is_manual() then
        return 0
    end

    if type(tick) ~= "number" then
        return 0
    end
    if tick~=tick or math.abs(tick)==math.huge then return 0 end
    local t = math.floor(tick) % 262144
    local cadence = settings.yawCadence
    local cycle = math.floor(t / cadence)
    local noise = cycleNoise(cycle)
    local direction = (noise < 0.5) and -1 or 1
    local phase = (t % cadence) / cadence
    local offset

    if (settings.profile==6 or settings.profile==8) then
        local state=settings.motionProfile and astralStates[movementLabel] or astralStates.Global
        state=state or astralStates.Global
        local scale=1
        if settings.motionProfile then
            if movementLabel=="Air" or movementLabel=="AirDuck" then scale=settings.airYawScale/100
            elseif movementLabel=="Crouch" or movementLabel=="DuckMove" then scale=settings.crouchYawScale/100 end
        end
        if settings.profile==8 then
            return math.sin(fullTurn*(t% (64*cadence))*state[5]*6/(64*cadence))*state[4]*settings.yaw/35*scale
        end
        local step=math.floor(t*6/(cadence*state[2]))
        local value=state[3]==3 and (step%3-1) or (state[3]==2 and (step%2*2-1) or (cycleNoise(step)*2-1))
        return value*state[1]*settings.yaw/45*scale
    elseif settings.profile==7 then
        -- Independent dwell, side and amplitude. No mutable RNG in the yaw callback.
        local span=cadence*2
        local pair=math.floor(t/span)
        local split=math.floor(cadence*(.64+.72*cycleNoise(pair*11+3)))
        local second=t%span>=split
        local side=cycleNoise(pair*11+5)<.5 and -1 or 1
        local power=cycleNoise(pair*11+(second and 7 or 8))
        local progress=second and (t%span-split)/(span-split) or (t%span)/split
        local amplitude=.71+.23*power+.055*math.sin(progress*fullTurn)
        offset=(second and -side or side)*amplitude
    elseif settings.profile == 1 then
        local anchor = math.floor(t / (2 * cadence))
        local sway = 0.13 * math.sin(t * 0.155)
        offset = (cycleNoise(anchor) * 2 - 1) * 0.62 + sway
    elseif settings.profile == 2 then
        offset = direction * (0.50 + 0.32 * noise) + 0.14 * math.sin(phase * fullTurn)
    elseif settings.profile == 3 then
        offset = 0.71 * math.sin(t * 0.157) + 0.29 * math.sin(t * 0.057 + seed % 13)
    elseif settings.profile == 4 then
        offset = steps[math.min(5, 1 + math.floor(noise * 5))] + 0.06 * math.sin(phase * fullTurn)
    else
        local progress = phase * phase * (3 - 2 * phase)
        local left = cycleNoise(cycle) * 2 - 1
        local right = cycleNoise(cycle + 1) * 2 - 1
        offset = (left + (right - left) * progress) * 0.77 + 0.17 * math.sin(phase * fullTurn)
    end

    local amount = settings.motionProfile and motionScale or 1
    return settings.yaw * offset * amount
end

local function setBodyLimit()
    aa.override_desync_limits(settings.body, settings.body)
    aa.override_body_yaw(settings.body > 0)
end

local function setAntiAim(enabled)
    if not hasAntiAim or settings.antiAim == enabled then
        return
    end
    if enabled then
        local ok, err = pcall(function()
            aa.override_yaw_modifier(yawModifier)
            if hasBodyYaw then
                setBodyLimit()
            end
            if settings.ghost and aa.override_show_fake then
                aa.override_show_fake(true)
            end
        end)
        if not ok then
            pcall(resetAntiAim)
            error(err, 0)
        end
    else
        if settings.lagActive then pcall(aa.override_fake_lag,false) end
        resetAntiAim()
        settings.lagActive=false
        motionScale, movementStart, movementTarget = 1, 1, 1
        movementLabel = "—"
    end
    settings.antiAim = enabled
end

local function applyTankPreset(preset)
    local priorProfile, priorYaw, priorBody = settings.profile, settings.yaw, settings.body
    local priorCadence, priorAir, priorCrouch = settings.yawCadence, settings.airYawScale, settings.crouchYawScale
    settings.profile, settings.yaw, settings.body = preset.profile, preset.yaw, preset.body
    settings.yawCadence, settings.airYawScale, settings.crouchYawScale = preset.cadence, preset.air, preset.crouch
    local ok, err = pcall(function()
        if settings.antiAim and hasBodyYaw then
            setBodyLimit()
        else
            setAntiAim(true)
        end
    end)
    if not ok then
        settings.profile, settings.yaw, settings.body = priorProfile, priorYaw, priorBody
        settings.yawCadence, settings.airYawScale, settings.crouchYawScale = priorCadence, priorAir, priorCrouch
        if settings.antiAim and hasBodyYaw then
            pcall(setBodyLimit)
        end
        error(err, 0)
    end
end

-- Resolver settings are owned only while the profile is active.
local resolverControls = hasResolver and {
    { read = rage.is_resolver_enabled, write = rage.set_resolver_enabled },
    { read = rage.get_resolver_mode, write = rage.set_resolver_mode },
    { read = rage.get_resolver_miss_limit, write = rage.set_resolver_miss_limit },
    { read = rage.get_resolver_baim_after_misses, write = rage.set_resolver_baim_after_misses },
} or {}
if hasRage then
    resolverControls[5] = { read = rage.is_enabled, write = rage.override_enabled }
    resolverControls[6] = { read = rage.get_hitchance, write = rage.override_hitchance }
    if rage.get_min_damage and rage.override_min_damage then
        resolverControls[7] = { read = rage.get_min_damage, write = rage.override_min_damage }
    end
end

for index = 3, 4 do
    local control = resolverControls[index]
    if control and (not control.read or not control.write) then
        resolverControls[index] = nil
    end
end

local function writeResolver(control, value)
    local current = control.read()
    if control.applied == nil or current ~= control.applied then
        control.previous = current
    end
    if current ~= value then
        control.write(value)
    end
    control.applied = value
end

local SAFE_POINT = "Override safe point"
local BODY_AIM = "Force body aim"
local SHOT_LIFETIME = 8
local resolverModes = { "Adaptive", "Freestanding", "Brute-force" }
local resolverPresets = {
    { name = "Maximum", mode = 1, resolveAfter = 1, safeAfter = 1, bodyFallback = 3, duration = 4, recovery = true },
    { name = "Precision", mode = 1, resolveAfter = 1, safeAfter = 2, bodyFallback = 0, duration = 5, recovery = false },
    { name = "Balanced", mode = 2, resolveAfter = 3, safeAfter = 3, bodyFallback = 0, duration = 2, recovery = false },
}
local records = {}
local shots = {}
local roundSerial = 0
local feedback = { hits = 0, misses = 0 }
local spreadCount, spreadUntil = 0, 0

local function restoreControl(control)
    if not control or control.applied == nil then return end
    local ok, current = pcall(control.read)
    if ok and current == control.applied and control.previous ~= nil then
        pcall(control.write, control.previous)
    end
    control.applied, control.previous = nil, nil
end

local aimUsers = { jump = false, peek = false }
local function syncRage(now, active)
    if not hasRage then return end
    local linked = active and settings.linkRage
    if not linked then spreadCount, spreadUntil = 0, 0 end
    if now >= spreadUntil then spreadCount = 0 end
    if linked or aimUsers.jump then
        local chance = aimUsers.jump and settings.jumpChance or math.min(95, settings.baseChance + settings.spreadBoost * spreadCount)
        if resolverControls[6].applied ~= chance then writeResolver(resolverControls[6], chance) end
    else
        restoreControl(resolverControls[6])
    end
    local damage = resolverControls[7]
    if damage and aimUsers.jump then
        if damage.applied ~= settings.jumpDamage then writeResolver(damage, settings.jumpDamage) end
    else
        restoreControl(damage)
    end
    if linked or aimUsers.jump or aimUsers.peek then
        if resolverControls[5].applied == nil then writeResolver(resolverControls[5], true) end
    else
        restoreControl(resolverControls[5])
    end
end

local function isForced(value)
    return value == true or value == "Force"
end

local function syncTargetFlag(record, flag, wanted)
    local owned = record.overrides[flag]
    if wanted then
        local current = plist.get(record.subject, flag)
        if not isForced(current) then
            plist.set(record.subject, flag, "Force")
            record.overrides[flag] = { previous = current }
        end
    elseif owned then
        if isForced(plist.get(record.subject, flag)) then
            local previous = owned.previous
            if previous == nil then previous = "-" end
            plist.set(record.subject, flag, previous)
        end
        record.overrides[flag] = nil
    end
end

-- Active-target angle estimator. All angles are wrapped before differencing.
local solver = {enabled=true, confidence=72, memory=12, jitter=45, lethal=true, indicators=true,
    nextSample=0, nextDamage=0, status=""}
solver.canLag=hasAntiAim and hasMethods(aa,{"override_fake_lag","override_fake_lag_limit"})
settings.motionLag=false
function solver.motionLag(now)
    local moving=movementLabel=="Moving" or movementLabel=="Air" or movementLabel=="AirDuck" or movementLabel=="DuckMove"
    local wanted=settings.motionLag and (settings.profile==6 or settings.profile==7) and moving
        and not solver.lastKey and not aimUsers.jump and not aimUsers.peek
        and not (ui and ui.is_menu_open and ui.is_menu_open())
        and not (settings.respectManual and aa.is_manual and aa.is_manual())
    if wanted and rage then
        local dt=rage.is_dt_active or rage.is_double_tap_active
        if dt and dt() then wanted=false end
        if not settings.resolver and rage.get_target and rage.get_target() then wanted=false end
    end
    if wanted and not settings.lagActive then
        aa.override_fake_lag_limit(3)
        if aa.override_fake_lag_variability then aa.override_fake_lag_variability(35) end
        aa.override_fake_lag(true)
        settings.lagActive=true
    elseif not wanted and settings.lagActive then
        aa.override_fake_lag(false)
        settings.lagActive=false
    end
end
local function wrap(v) return (v+180)%360-180 end
local function finite(v) return type(v)=="number" and v==v and math.abs(v)<math.huge end
local yawFlag,yawValue="Force body yaw","Force body yaw value"

local function releaseYaw(r)
    if not r or not r.yawOwner then return end
    local owner=r.yawOwner
    local ok=pcall(function()
        if plist.get(r.subject,yawValue)==owner.value then
            if plist.get(r.subject,yawFlag)==true then plist.set(r.subject,yawFlag,false) end
            plist.set(r.subject,yawValue,owner.before)
        end
    end)
    if ok then r.yawOwner=nil end
end

local function applyYaw(r,angle)
    local current=plist.get(r.subject,yawValue)
    local forced=plist.get(r.subject,yawFlag)
    local owner=r.yawOwner
    if owner and (current~=owner.value or forced~=true) then
        r.yawOwner=nil
        r.manual=true
        return
    end
    if r.manual or (not owner and (forced~=false or not finite(current))) then return end
    angle=math.floor(wrap(angle)+0.5)
    if owner and math.abs(wrap(current-angle))<2 then return end
    owner=owner or {before=current}
    r.yawOwner=owner
    owner.value=angle
    plist.set(r.subject,yawValue,angle)
    if not forced then plist.set(r.subject,yawFlag,true) end
end

-- Compare two frames of reference: fixed world yaw and offset during a turn.
local function estimate(h)
    local n=#h
    local last=h[n]
    local world,relative,turn,flips,sign=0,0,0,0,0
    local drift=0
    for i=1,n do
        local s=h[i]
        local d=wrap(s.feet-last.feet)
        local e=wrap(s.eye-last.eye)
        if math.abs(d)<=14 then world=world+1 end
        if math.abs(wrap(d-e))<=8 then relative=relative+1 end
        if i>1 then
            local jump=wrap(s.eye-h[i-1].eye)
            if math.abs(jump)>=solver.jitter then
                if jump*sign<0 then flips=flips+1 end
                sign=jump
            end
            turn=turn+jump
            drift=drift+math.abs(jump)
        end
    end
    local jitter=flips>=2
    local rotating=not jitter and math.abs(turn)>=6 and math.abs(turn)>=0.8*drift and relative>=n*0.8
    local stable=rotating and relative or world
    if stable<n*0.7 then return end
    local total,weights=0,0
    for i=1,n do
        local s=h[i]
        local d=wrap(s.feet-last.feet)
        if rotating then d=wrap(d-wrap(s.eye-last.eye)) end
        -- Downweight outliers, favor the latest samples on small corrections.
        if math.abs(d)<=(rotating and 8 or 14) then
            local w=i*math.min(1,4/math.max(1,math.abs(d)))
            total,weights=total+d*w,weights+w
        end
    end
    return wrap(last.feet+total/weights),50*stable/n+(jitter and stable>=n-1 and 10 or 0)
end

local function refine(r,now,eye,candidate,score)
    local memories=r.memory and r.memory[r.state]
    if not memories then return candidate,score end
    -- Astral stores a successful side and blocks failed offsets per opponent and movement state.
    if settings.astral then
        for i=#memories,1,-1 do
            local m=memories[i]
            local age=now-m.time
            local yaw=wrap(eye+m.offset)
            if age>=0 and age<solver.memory and math.abs(wrap(yaw-candidate))<=13 then
                if not m.hit then return nil end
                local hold=false
                if settings.astralHold and age<1.2 and rage and rage.is_dt_active then
                    local ok,active=pcall(rage.is_dt_active)
                    hold=ok and active==true
                end
                local limit=hold and 10 or 5
                local delta=wrap(yaw-candidate)
                local adjusted=wrap(candidate+math.clamp(delta,-limit,limit))
                return adjusted,score+(hold and 12 or 7)
            end
        end
    end
    local weighted,weight=0,0
    for i=#memories,1,-1 do
        local m=memories[i]
        local age=now-m.time
        if age>=solver.memory then
            table.remove(memories,i)
        else
            local errorDeg=wrap(eye+m.offset-candidate)
            if math.abs(errorDeg)<=(settings.astral and 13 or 18) then
                -- A recent confirmed failure vetoes this offset, even at high scores.
                if not m.hit then
                    if weight==0 then return nil end
                    break
                end
                local factor=math.exp(-2*age/solver.memory)*(1-math.abs(errorDeg)/24)
                weighted=weighted+factor*errorDeg
                weight=weight+factor
            end
        end
    end
    if weight>0 then
        -- Limit historical bias when several recent measurements agree.
        local correction=weighted/weight*math.min(.5,weight/(1+weight))
        candidate=wrap(candidate+math.clamp(correction,-4,4))
    end
    return candidate,score+math.min(15*weight,15)
end

-- Keep discontinuous observations separate from the smooth-turn estimator.
-- Two matching cycles plus a repeated phase require tight independent corroboration.
-- Noisy observations still require three complete cycles. Keep only the last 30 ticks.
function solver.periodicYaw(r, sample, tick, now)
    local list=r.cycles
    local byTick=finite(tick)
    if not list or r.byTick~=byTick or (byTick and tick<r.cycleClock)
        or (not byTick and now-r.cycleAt>0.065) then
        list={}
        r.cycles=list
    end
    r.byTick,r.cycleAt=byTick,now
    local clock=byTick and tick or ((r.cycleClock or 0)+1)
    r.cycleClock=clock
    local idx=clock%30+1
    sample.clock=clock
    list[idx]=sample
    local previous=list[(clock-1)%30+1]
    if not previous or previous.clock~=clock-1 then return end
    for period=2,10 do
        local first=list[(clock-3*period+1)%30+1]
        local early=not first or first.clock~=clock-3*period+1
        local oldest=list[(clock-2*period)%30+1]
        local priorPhase=list[(clock-period)%30+1]
        if oldest and oldest.clock==clock-2*period and priorPhase and priorPhase.clock==clock-period
            and math.abs(wrap(priorPhase.feet-sample.feet))<=8
            and math.abs(wrap(priorPhase.eye-sample.eye))<=12 then
            local valid,range,noise=true,0,0
            for j=0,(early and period or period*2-1) do
                local a=list[(clock-j)%30+1]
                local b=list[(clock-j-period)%30+1]
                if not a or not b or a.clock~=clock-j or b.clock~=clock-j-period then
                    valid=false break
                end
                local diff=math.abs(wrap(a.feet-b.feet))
                local eyeDiff=math.abs(wrap(a.eye-b.eye))
                if diff>8 or eyeDiff>12 then valid=false break end
                if early and (not a.coherent or not b.coherent or diff>3 or eyeDiff>4
                    or math.abs(wrap(a.torso-b.torso))>3) then valid=false break end
                range=math.max(range,math.abs(wrap(a.feet-sample.feet)))
                noise=math.max(noise,diff)
            end
            if valid and range>=solver.jitter then
                local prior=list[(clock-period)%30+1]
                local older=list[(clock-period*2)%30+1]
                local correction=(2*wrap(prior.feet-sample.feet)+wrap(older.feet-sample.feet))/6
                return wrap(sample.feet+correction),(early and 47 or 56)-noise
            end
        end
    end
end



-- Opossum motion classification, sampled only for the current target.
function solver.classify(r,sample,pitch)
    local list=r.pattern or {}
    r.pattern=list
    sample.pitch=finite(pitch) and pitch or nil
    list[#list+1]=sample
    if #list>8 then table.remove(list,1) end
    local low,high,steps,sign,flips,last=90,-90,0,0,0,0
    for i,point in ipairs(list) do
        if point.pitch then low=math.min(low,point.pitch) high=math.max(high,point.pitch) end
        if i>1 then
            local diff=wrap(point.eye-list[i-1].eye)
            if math.abs(diff)>=6 then
                steps=steps+1
                sign=sign+(diff>0 and 1 or -1)
            end
            if math.abs(diff)>=18 then
                if last*diff<0 then flips=flips+1 end
                last=diff
            end
        end
    end
    -- Require repeated pitch changes and a fresh transition.
    if #list>=3 and high-low>45 then
        local changes=0
        for i=2,#list do
            local x,y=list[i-1].pitch,list[i].pitch
            if x and y and math.abs(x-y)>45 then changes=changes+1 end
        end
        if changes>=2 and finite(pitch) and list[#list-1].pitch and math.abs(pitch-list[#list-1].pitch)>45 then return "PITCH" end
    end
    if steps>=4 and math.abs(sign)>=steps-1 then
        local latest=wrap(sample.eye-list[#list-1].eye)
        if latest*sign>0 and math.abs(latest)>=6 then return "SPIN" end
    end
    if flips>=2 then return "JITTER" end
    if math.abs(wrap(sample.eye-sample.feet))>=6 then return "STATIC" end
end

local function observe(r,now,tick)
    if finite(tick) and r.tick==tick and r.sampleTime then
        if now-r.sampleTime>0.20 then releaseYaw(r) r.history=nil end
        return
    end
    local gap=finite(tick) and finite(r.tick) and tick~=r.tick+1
    if gap then
        releaseYaw(r)
        r.history,r.cycles=nil,nil
    end
    r.tick=tick
    local a=entity.get_anim_state(r.player)
    if not a or not finite(a.eye_angles_y) or not finite(a.goal_feet_yaw) then
        r.history=nil
        releaseYaw(r)
        return
    end
    local eye,feet=wrap(a.eye_angles_y),wrap(a.goal_feet_yaw)
    local info=entity.get_info and entity.get_info(r.player)
    if info and info.is_alive==false then releaseYaw(r) r.history=nil return end
    local state=info and info.state or "unknown"
    if state~=r.state or now-(r.sampleTime or 0)>0.20 then
        releaseYaw(r)
        r.history={}
    end
    r.state,r.sampleTime=state,now
    local h=r.history or {}
    if #h==0 then r.cycles,r.pattern,r.defUntil=nil,nil,nil end
    local coherent=finite(a.torso_yaw) and math.abs(wrap(a.torso_yaw-feet))<=6
        and finite(a.desync) and math.abs(math.abs(wrap(feet-eye))-math.abs(a.desync))<=5
    local sample={eye=eye,feet=feet,coherent=coherent,time=now,torso=a.torso_yaw}
    if settings.opossum then r.motion=solver.classify(r,sample,a.eye_angles_x) end
    local cycle,cycleScore=solver.periodicYaw(r,sample,tick,now)
    if settings.astral then
        local last=h[#h]
        sample.rawPitch=finite(a.eye_angles_x) and a.eye_angles_x or nil
        if settings.astralDef and last and last.clock+1==sample.clock and
            (math.abs(wrap(eye-last.eye))>125 or (last.rawPitch and sample.rawPitch and math.abs(sample.rawPitch-last.rawPitch)>105)) then
            r.defUntil=sample.clock+5
        end
        if settings.astralDef and r.defUntil and sample.clock<r.defUntil and not cycle then
            r.motion="DEF"
        elseif cycle and r.motion~="SPIN" and r.motion~="PITCH" then r.motion="CYCLE"
        elseif #h>=5 and (not r.motion or r.motion=="STATIC") then
            local lo,hi=math.abs(wrap(eye-feet)),math.abs(wrap(eye-feet))
            for i=#h-4,#h do
                local delta=math.abs(wrap(h[i].eye-h[i].feet))
                lo,hi=math.min(lo,delta),math.max(hi,delta)
            end
            if hi-lo>=30 then r.motion="DELTA" end
        end
    end
    if #h>0 and math.abs(wrap(feet-h[#h].feet))>55 then h={} end
    r.history=h
    h[#h+1]=sample
    if #h>8 then table.remove(h,1) end
    local candidate,score
    local n=#h
    local prev=h[n-1]
    local prior=h[n-2]
    -- Reject one isolated excursion, then start a new window on confirmation.
    if n>=3 and prev.coherent and coherent and prior.coherent
        and sample.clock==prev.clock+1 and prev.clock==prior.clock+1
        and now-prev.time<=.055 and math.abs(wrap(prev.feet-prior.feet))>14 then
        if math.abs(wrap(feet-prior.feet))<=4 and math.abs(wrap(eye-prior.eye))<=5 then
            if n>=5 and math.abs(wrap(h[n-3].feet-prior.feet))<=5 then
                table.remove(h,n-1)
                n=n-1
            end
        elseif math.abs(wrap(feet-prev.feet))<=5 and math.abs(wrap(eye-prev.eye))<=6 then
            h={prev,sample}
            r.history=h
            n=2
        end
    end
    if n>=4 then
        local jump=math.abs(wrap(feet-h[n-1].feet))
        local settled=math.abs(wrap(h[n-1].feet-h[n-2].feet))<=5
            and math.abs(wrap(h[n-2].feet-h[n-3].feet))<=5
        if jump<=14 or not settled then candidate,score=estimate(h) end
        -- A stable torso can disambiguate small alternating foot-angle errors.
        if candidate and coherent then
            local anchor=wrap(a.torso_yaw)
            local lo,hi,total=0,0,0
            local valid=true
            for i=n-3,n do
                local point=h[i]
                if not point.coherent or math.abs(wrap(point.torso-anchor))>2 then valid=false break end
                local diff=wrap(point.feet-anchor)
                lo,hi=math.min(lo,diff),math.max(hi,diff)
                total=total+wrap(point.torso-anchor)
            end
            if valid and lo<=-2 and hi>=2 then candidate=wrap(anchor+total*.25) end
        end
    elseif #h>=2 and coherent then
        -- Short start only for corroborated, consecutive samples. Normal memory veto still applies.
        local prev=h[#h-1]
        local delta=wrap(feet-prev.feet)
        if prev.coherent and prev.clock+1==sample.clock and now-prev.time<=.055
            and math.abs(delta)<=6 and math.abs(wrap(eye-prev.eye-delta))<=4 then
            candidate,score=feet,36
        elseif #h==3 and prev.coherent and h[1].coherent
            and h[1].clock+2==sample.clock and prev.clock+1==sample.clock
            and now-h[1].time<=.10 and math.abs(delta)<=5
            and math.abs(wrap(feet-h[1].feet))<=5
            and math.abs(wrap(eye-h[1].eye))<=8
            and math.abs(wrap(eye-prev.eye))>=solver.jitter then
            -- A-B-A yaw change around a stable, corroborated body direction.
            candidate,score=wrap(feet+(wrap(prev.feet-feet)+wrap(h[1].feet-feet))/3),38
        end
    end
    -- Large steady turns reset the short history. Use the independent motion window
    -- only when all five samples agree on rotation, offset and torso direction.
    if not candidate and not cycle and r.motion=="SPIN" and coherent then
        local list=r.pattern
        local n=#list
        local step=wrap(feet-list[n-1].feet)
        local valid=math.abs(step)>55 and math.abs(step)<=80
        if valid then
            for i=n-4,n-1 do
                local point,after=list[i],list[i+1]
                if not point.coherent or after.clock~=point.clock+1 or after.time-point.time>.055
                    or math.abs(wrap(after.feet-point.feet-step))>3
                    or math.abs(wrap(point.feet-point.eye-feet+eye))>4 then
                    valid=false break
                end
            end
        end
        if valid then candidate,score=feet,44 end
    end
    if not candidate and cycle and finite(a.torso_yaw) and math.abs(wrap(a.torso_yaw-cycle))<=14 then
        candidate,score=cycle,cycleScore
    end
    if settings.astral and r.motion=="DEF" and not coherent then
        releaseYaw(r)
        return
    end
    if not candidate or (finite(a.torso_yaw) and math.abs(wrap(a.torso_yaw-candidate))>34) then
        releaseYaw(r)
        return
    end
    if finite(a.torso_yaw) and math.abs(wrap(a.torso_yaw-candidate))<=18 then score=score+25 end
    if finite(a.desync) and math.abs(math.abs(wrap(feet-eye))-math.abs(a.desync))<=12 then score=score+15 end
    candidate,score=refine(r,now,eye,candidate,score)
    if not candidate or score<solver.confidence or math.abs(wrap(candidate-eye))>86 then
        releaseYaw(r)
    else
        applyYaw(r,candidate)
    end
end

local function learnAngle(r,shot,event,hit)
    if not shot.state or not shot.offset or event.id<=(r.lastLearned or -math.huge) then return end
    if hit and tostring(event.hitbox):lower()~="head" then return end
    r.memory=r.memory or {}
    local memories=r.memory[shot.state] or {}
    r.memory[shot.state]=memories
    if settings.astral then
        for i=#memories,1,-1 do
            if math.abs(wrap(memories[i].offset-shot.offset))<=13 then table.remove(memories,i) end
        end
    end
    memories[#memories+1]={offset=shot.offset,hit=hit,time=shot.time}
    if #memories>8 then table.remove(memories,1) end
    r.lastLearned=event.id
    if not hit and r.state==shot.state and r.yawOwner then
        local h=r.history
        if h and #h>0 and math.abs(wrap(r.yawOwner.value-h[#h].eye-shot.offset))<=18 then
            releaseYaw(r)
        end
    end
end

local function newRecord(key,player)
    return {subject=player or key,player=player,resetId=-math.huge,angleMisses={},overrides={}}
end

local function releaseTargetOverrides(record)
    releaseYaw(record)
    if solver.focus==record then solver.focus=nil solver.status="" end
    if hasSafePoint then
        pcall(syncTargetFlag, record, SAFE_POINT, false)
        pcall(syncTargetFlag, record, BODY_AIM, false)
    end
end

local function countResolverMisses(record, now)
    if not record then return 0 end
    local count = 0
    for id, shotTime in pairs(record.angleMisses) do
        if id <= record.resetId or now - shotTime > settings.safeDuration then
            record.angleMisses[id] = nil
        else
            count = count + 1
        end
    end
    return count
end

local function syncTargetOverrides(record, now)
    if not hasSafePoint or record.dead then return end
    local misses = countResolverMisses(record, now)
    local recovery = record.caution or settings.bodyRecovery and now < (record.safeUntil or 0)
    syncTargetFlag(record, SAFE_POINT, settings.useSafePoint and (misses >= settings.safeAfter or recovery))
    local threshold = settings.bodyFallback
    local useBody = threshold > 0 and misses >= threshold
    -- Sample only the active opponent one miss before the normal fallback.
    if not record.lethal and settings.linkRage and threshold >= 2 and misses == threshold - 1 and record.player
        and rage.get_target and rage.get_damage and rage.get_min_damage and client.eye_position then
        local target = rage.get_target()
        if target and target.player == record.player then
            local ok, better = pcall(function()
                local chest = rage.get_hitchance(record.player, "chest")
                local head = rage.get_hitchance(record.player, "head")
                if chest < (resolverControls[6].applied or settings.baseChance) or chest < head + 15 then return false end
                local damage = rage.get_damage(client.eye_position(), record.player, "chest")
                return damage > 0 and damage >= rage.get_min_damage()
            end)
            useBody = ok and better
        end
    end
    syncTargetFlag(record, BODY_AIM, useBody or (settings.linkRage and threshold>0 and solver.lethal and record.lethal==true))
end

local function nativeBodyThreshold()
    if hasSafePoint then return 0 end
    if settings.useSafePoint then return settings.safeAfter end
    return 0
end

local function forgetTarget(key)
    if key~=nil and solver.lastKey==key then solver.lastKey,solver.lastTick=nil,nil end
    local record = key and records[key]
    if record then
        releaseTargetOverrides(record)
        records[key] = nil
    end
end

local function clearResolverHistory()
    if solver.fireFor then solver.fireFor(nil,os.clock()) end
    solver.lastTick,solver.lastKey,solver.lastEvent=nil,nil,nil
    solver.spreadTarget=nil
    solver.nextSample,solver.nextDamage=0,0
    for _, record in pairs(records) do
        releaseTargetOverrides(record)
    end
    records = {}
    shots = {}
    feedback.hits, feedback.misses = 0, 0
    spreadCount, spreadUntil = 0, 0
end

local function restoreResolverControls()
    syncRage(os.clock(), false)
    for index = 4, 1, -1 do
        restoreControl(resolverControls[index])
    end
end

local function setResolver(enabled)
    if not hasResolver or settings.resolver == enabled then
        return
    end
    if enabled then
        local ok, err = pcall(function()
            writeResolver(resolverControls[1], true)
            syncRage(os.clock(), true)
            writeResolver(resolverControls[2], resolverModes[settings.resolverMode])
            if resolverControls[3] then
                writeResolver(resolverControls[3], settings.resolveAfter)
            end
            if resolverControls[4] then
                writeResolver(resolverControls[4], nativeBodyThreshold())
            end
        end)
        if not ok then
            restoreResolverControls()
            error(err, 0)
        end
    else
        clearResolverHistory()
        restoreResolverControls()
    end
    settings.resolver = enabled
end

local function playerFor(slot)
    if slot ~= nil and entity and entity.get_player then
        return entity.get_player(slot)
    end
    return nil
end

local function targetKey(slot, player)
    if type(slot) == "number" then
        return slot
    end
    if player and entity and entity.get_player_slot then
        local ok, index = pcall(entity.get_player_slot, player)
        if ok and type(index) == "number" then return index end
    end
    return player
end

local function currentTarget()
    local target = rage and rage.get_target and rage.get_target()
    if not target then
        return nil, nil, nil
    end
    local player = target.player or playerFor(target.slot)
    return target, player, targetKey(target.slot, player)
end

local function clearFocus(now)
    local old=solver.focus
    solver.focus=nil
    solver.status=""
    if old then
        releaseYaw(old)
        old.history,old.cycles=nil,nil
        old.lethal,old.caution,old.motion,old.pattern=false,false,nil,nil
        if records[old.key]==old then syncTargetOverrides(old,now) end
    end
end

local function lethalChest(r)
    if not (rage.get_damage and rage.get_hitchance and entity.get_player_health and client.eye_position) then return false end
    local hp=entity.get_player_health(r.player)
    if not finite(hp) or hp<=0 then return false end
    local hc=rage.get_hitchance(r.player,"chest")
    if not finite(hc) or hc<math.max(55,resolverControls[6].applied or settings.baseChance) then return false end
    local damage=rage.get_damage(client.eye_position(),r.player,"chest")
    return finite(damage) and damage>=hp
end

local function adaptResolver(key, now)
    if not settings.resolver or not resolverControls[3] then
        return 0
    end
    local recent = countResolverMisses(key and records[key], now)
    local control = resolverControls[3]
    local desired = math.max(1, settings.resolveAfter - recent)
    if control.applied ~= desired then writeResolver(control, desired) end
    return recent
end

local function trackFocus(now,eventTick)
    local tick=eventTick
    if not finite(tick) and globals and type(globals.tickcount)=="function" then
        local ok,value=pcall(globals.tickcount)
        if ok and finite(value) then tick=value end
    end
    if not finite(tick) then
        tick=nil
        solver.nextSample=now+1/64
    end
    if tick and solver.lastTick==tick then
        local r=solver.focus
        if r and r.sampleTime and now-r.sampleTime>0.20 then
            releaseYaw(r)
            r.history,r.cycles,r.pattern,r.motion=nil,nil,nil,nil
            if r.caution then r.caution=false syncTargetOverrides(r,now) end
            solver.status=""
        end
        return
    end
    local _,player,key=currentTarget()
    local r=key and records[key]
    if r and player and r.player~=player then forgetTarget(key) r=nil end
    if solver.spreadTarget~=r or (spreadCount>0 and now>=spreadUntil) then
        solver.spreadTarget=r
        spreadCount,spreadUntil=r and r.spreadCount or 0,r and r.spreadUntil or 0
        syncRage(now,true)
    end
    if solver.lastKey~=key or (r and next(r.angleMisses)) then
        local count=adaptResolver(key,now)
        if r and r.activeMisses~=count then
            if hasSafePoint and r.activeMisses then syncTargetOverrides(r,now) end
            r.activeMisses=count
        end
    end
    solver.lastKey,solver.lastTick=key,tick
    if key and settings.lagActive then pcall(solver.motionLag,now) end
    if solver.fireFor then
        solver.lastLive=now
        solver.fireFor(player and not (r and r.dead) and key or nil,now)
    end
    if r and r.dead then
        if solver.focus then clearFocus(now) end
        return
    end
    if solver.focus and (solver.focus~=r or not player) then clearFocus(now) end
    if not player or not key or not hasSafePoint then
        return
    end
    if not r then r=newRecord(key,player) records[key]=r end
    if solver.focus~=r then
        solver.focus,r.key=r,key
        solver.nextDamage=0
        if next(r.angleMisses) or next(r.overrides) then syncTargetOverrides(r,now) end
    end
    if r.safeUntil and r.safeUntil>0 and now>=r.safeUntil then
        r.safeUntil=0
        syncTargetOverrides(r,now)
    end
    local oldState=r.state
    r.motion=nil
    if solver.enabled and entity and entity.get_anim_state and now>=(r.retryAt or 0) then
        local ok=pcall(observe,r,now,tick)
        if not ok then
            releaseYaw(r)
            r.history,r.cycles=nil,nil
            r.retryDelay=math.min(.25,(r.retryDelay or .0125)*2)
            r.retryAt=now+r.retryDelay
        else
            r.retryDelay=nil
        end
    else
        releaseYaw(r)
    end
    local caution=(settings.opossum and (r.motion=="SPIN" or r.motion=="PITCH")) or (settings.astral and r.motion=="DEF") or false
    if caution~=(r.caution==true) then
        r.caution=caution
        syncTargetOverrides(r,now)
    end
    if now>=solver.nextDamage or (oldState~=r.state and now+0.04>=solver.nextDamage) then
        solver.nextDamage=now+.08
        local wanted=false
        if solver.lethal and settings.linkRage and settings.bodyFallback>0 then
            local ok,result=pcall(lethalChest,r)
            wanted=ok and result==true
        end
        if wanted~=(r.lethal==true) then r.lethal=wanted syncTargetOverrides(r,now) end
    end
    solver.status=(r.motion and r.motion.."  " or "")..(r.yawOwner and "LOCK  " or "")..(r.overrides[SAFE_POINT] and "SAFE  " or "")..(r.overrides[BODY_AIM] and "BODY" or "")
end

-- Use simulation ticks when available. Render fallback handles missing or stopped tick callbacks.
function solver.step(now,eventTick)
    if not settings.resolver or solver.stopped or solver.busy then return end
    if eventTick==nil then
        if solver.lastEvent and now-solver.lastEvent<.035 then return end
        if now<solver.nextSample then return end
    else
        solver.lastEvent=now
    end
    solver.nextSample=now
    solver.busy=true
    local ok,err=pcall(trackFocus,now,eventTick)
    solver.busy=false
    if not ok then
        solver.lastTick,solver.lastKey=nil,nil
        pcall(clearFocus,now)
        if solver.fireFor then solver.fireFor(nil,now) end
        if solver.lastError~=tostring(err) then
            solver.lastError=tostring(err)
            log(solver.lastError)
        end
    else
        solver.lastError=nil
    end
end

function solver.connectTicks()
    if hasResolver and events and type(events.on_tick)=="function" then
        local ok,connection=pcall(events.on_tick,function(tick)
            if settings.resolver and not solver.stopped then
                solver.step(os.clock(),finite(tick) and tick or false)
            end
        end)
        if ok then solver.tickConnection=connection end
    end
end

function solver.stopTicks()
    solver.stopped=true
    if solver.tickConnection then
        pcall(function() solver.tickConnection:Disconnect() end)
        solver.tickConnection=nil
    end
end

local function finishShot(event, hit)
    if not settings.resolver or not event or type(event.id) ~= "number" then
        return
    end
    local shot = shots[event.id]
    if shot and type(event.target) == "number" and type(shot.key) == "number" and event.target ~= shot.key then
        return
    end
    shots[event.id] = nil
    local now = os.clock()
    if not shot or records[shot.key] ~= shot.record or now - shot.time > SHOT_LIFETIME then
        return
    end

    local record = shot.record
    if record.dead or event.id<=record.resetId then return end
    local reason = type(event.reason) == "string" and event.reason:lower() or nil
    if settings.linkRage and shot.linked and event.id>(record.spreadId or -math.huge)
        and (hit or reason=="spread" or reason=="death") then
        record.spreadId=event.id
        local recent=now<(record.spreadUntil or 0) and record.spreadCount or 0
        record.spreadCount=reason=="spread" and not hit and math.min(2,recent+1) or 0
        record.spreadUntil=now+1.5
        local _,_,activeKey=currentTarget()
        if activeKey==shot.key then
            solver.spreadTarget=record
            spreadCount,spreadUntil=record.spreadCount,record.spreadUntil
            syncRage(now,true)
        end
    end
    if hit or reason == "death" then
        local hitbox = type(event.hitbox) == "string" and event.hitbox:lower() or ""
        local bodyHit = hitbox == "chest" or hitbox == "pelvis" or hitbox == "stomach" or hitbox == "body"
        local activeBody = record.overrides[BODY_AIM] ~= nil
        local targetAlive = type(event.health_remaining) ~= "number" or event.health_remaining > 0
        if hit then
            feedback.hits = feedback.hits + 1
            if event.id>(record.lastOutcome or -math.huge) then learnAngle(record,shot,event,true) end
        end
        if (not hit or not targetAlive) and event.id>(record.lastOutcome or -math.huge) then
            releaseYaw(record)
            record.memory,record.history,record.lethal=nil,nil,false
            record.dead=true
            if solver.fireKey==shot.key and solver.fireFor then solver.fireFor(nil,now) end
            record.angleMisses={}
            releaseTargetOverrides(record)
        end
        record.resetId = math.max(record.resetId, event.id)
        record.safeUntil = 0
        if hit and bodyHit and activeBody and targetAlive and settings.bodyRecovery then
            record.safeUntil = now + math.min(settings.safeDuration, 0.80)
        end
    elseif reason == "resolver" and event.id > record.resetId then
        if event.id>(record.lastOutcome or -math.huge) then learnAngle(record,shot,event,false) end
        record.angleMisses[event.id] = shot.time
        feedback.misses = feedback.misses + 1
    else
        return
    end
    record.lastOutcome=math.max(record.lastOutcome or -math.huge,event.id)
    if not record.dead then
        syncTargetOverrides(record,now)
        record.activeMisses=countResolverMisses(record,now)
    end
    local _, _, currentKey = currentTarget()
    if currentKey==shot.key or currentKey~=solver.lastKey then
        adaptResolver(currentKey,now)
        solver.lastKey=currentKey
    end
    if currentKey==shot.key then solver.nextDamage=0 end
end

local onPeekShot
if hasResolver or hasRage then
    client.set_event_callback("aim_fire", function(event)
        if solver.stopShot then pcall(solver.stopShot,os.clock()) end
        if onPeekShot then onPeekShot() end
        if not settings.resolver or not event or type(event.id) ~= "number" then
            return
        end
        local player = event.player or playerFor(event.target)
        local key = targetKey(event.target, player)
        if key == nil then
            return
        end
        local record = records[key]
        if record and player and record.player and player ~= record.player then
            forgetTarget(key)
            record = nil
        end
        if not record then
            record = newRecord(key,player)
            records[key] = record
        elseif player and not record.player then
            releaseTargetOverrides(record)
            record.subject, record.player = player, player
            syncTargetOverrides(record, os.clock())
        end
        local now=os.clock()
        local shot={key=key,record=record,time=now,linked=settings.linkRage}
        local h=record.history
        local yaw=event.resolved_yaw
        if not finite(yaw) and record.yawOwner then yaw=record.yawOwner.value end
        if h and #h>0 and now-record.sampleTime<0.12 and finite(yaw)
            and tostring(event.hitbox):lower()=="head" then
            shot.state,shot.offset=record.state,wrap(yaw-h[#h].eye)
        end
        shots[event.id]=shot
    end)
    client.set_event_callback("aim_hit", function(event)
        if solver.notifyShot then pcall(solver.notifyShot,event,true) end
        finishShot(event, true)
    end)
    client.set_event_callback("aim_miss", function(event)
        if solver.notifyShot then pcall(solver.notifyShot,event,false) end
        finishShot(event, false)
    end)
    client.set_event_callback("player_spawn", function(event)
        if event then
            local key=targetKey(event.slot,event.player)
            if solver.fireFor and solver.fireKey==key then solver.fireFor(nil,os.clock()) end
            forgetTarget(key)
        end
    end)
end

local function resetRound()
    roundSerial = roundSerial + 1
    clearResolverHistory()
    if settings.resolver then syncRage(os.clock(), true) end
end

client.set_event_callback("round_start", resetRound)
client.set_event_callback("round_end", resetRound)

-- Native SynUI controls. Drawing is reserved for in-game indicators.
local tab = menu.new_tab("gothicadeath", "rbxassetid://10734975692")
local header = tab:new_section("gothicadeath", "Left")
local titles = { "Resolver", "Anti Aim", "Visual", "Misc" }
local selector = header:new_combobox("Section", titles, titles[1])
local tankSection, resolverSection, visualSection, peekSection
local tankExtra, resolverExtra, visualExtra, peekExtra
local refreshPage
if selector.set_visible or selector._elem then
    local main = tab:new_section("Main", "Left")
    local extra = tab:new_section("Extra", "Right")
    local pages, selected = {}, nil
    local function visible(item, show)
        if item.set_visible then pcall(item.set_visible,item,show) end
        if type(item)=="table" and item._elem and item._elem.Row then
            pcall(function() item._elem.Row.Visible=show end)
        end
    end
    local function section(panel, title)
        local proxy = {}
        pages[title] = pages[title] or {}
        for _, method in ipairs({"new_label","new_button","new_toggle","new_slider","new_combobox","new_keybind","new_colorpicker"}) do
            local name=method
            proxy[name]=function(_, ...)
                local item=panel[name](panel,...)
                if item then
                    table.insert(pages[title],item)
                    visible(item,title==selector:get())
                end
                return item
            end
        end
        return proxy
    end
    local function page(title)
        return section(main,title),section(extra,title)
    end
    resolverSection,resolverExtra=page(titles[1])
    tankSection,tankExtra=page(titles[2])
    visualSection,visualExtra=page(titles[3])
    peekSection,peekExtra=page(titles[4])
    refreshPage=function(force)
        local choice=selector:get()
        if not pages[choice] then choice=titles[1] end
        if choice==selected and not force then return end
        selected=choice
        for title,items in pairs(pages) do
            for _,item in ipairs(items) do visible(item,title==choice) end
        end
    end
    selector:set_callback(function() refreshPage(false) end)
else
    tankSection = tab:new_section("TANK", "Left")
    resolverSection = tab:new_section("Resolver", "Right")
    visualSection = tab:new_section("Visuals", "Left")
    peekSection = tab:new_section("Peek Guide", "Right")
    tankExtra,resolverExtra,visualExtra,peekExtra=tankSection,resolverSection,visualSection,peekSection
end
local controls = {}
local syncing = false

local function refreshControls()
    syncing = true
    for _, control in ipairs(controls) do
        local expected = control.read()
        if control.handle:get() ~= expected then
            control.handle:set(expected, true)
        end
    end
    syncing = false
end

local function applyChange(change, value)
    local ok, err = pcall(change, value)
    if not ok then log(tostring(err)) end
    local syncOk, syncErr = pcall(refreshControls)
    syncing = false
    if not syncOk then log(tostring(syncErr)) end
end

local function bindControl(handle, read, apply)
    controls[#controls + 1] = { handle = handle, read = read }
    handle:set_callback(function()
        if syncing then return end
        applyChange(apply, handle:get())
    end)
end

local function toggleControl(section, label, key, apply)
    local handle = section:new_toggle(label, settings[key])
    bindControl(handle, function() return settings[key] end, function(value)
        if apply then apply(value) else settings[key] = value end
    end)
end

local function sliderControl(section, label, key, low, high, suffix, apply)
    local handle = section:new_slider(label, low, high, settings[key], 0, suffix)
    bindControl(handle, function() return settings[key] end, function(value)
        if type(value) ~= "number" then return end
        local before = settings[key]
        settings[key] = math.floor(math.clamp(value, low, high) + 0.5)
        if apply then
            local ok, err = pcall(apply)
            if not ok then
                settings[key] = before
                error(err, 0)
            end
        end
    end)
end

local function modeControl(section, label, key, choices, apply)
    local handle = section:new_combobox(label, choices, choices[settings[key]])
    bindControl(handle, function() return choices[settings[key]] end, function(value)
        for index, name in ipairs(choices) do
            if value == name then
                local before = settings[key]
                settings[key] = index
                if apply then
                    local ok, err = pcall(apply)
                    if not ok then
                        settings[key] = before
                        error(err, 0)
                    end
                end
                break
            end
        end
    end)
end

if hasAntiAim then
    toggleControl(tankSection, "Enable Anti-Aim [" .. TANK_KEY .. "]", "antiAim", setAntiAim)
    modeControl(tankSection, "Yaw profile", "profile", profiles)
    sliderControl(tankSection, "Yaw range", "yaw", 0, 75, " deg")
    sliderControl(tankSection, "Yaw cadence", "yawCadence", 5, 18, " ticks")
    if hasBodyYaw then
        sliderControl(tankSection, "Body yaw limit", "body", 0, 86, " deg", function()
            if settings.antiAim then setBodyLimit() end
        end)
    end
    toggleControl(tankExtra, "Respect manual yaw", "respectManual")
    toggleControl(tankExtra, "Movement adaptation", "motionProfile")
    sliderControl(tankExtra, "Air yaw range", "airYawScale", 50, 100, "%")
    sliderControl(tankExtra, "Crouch yaw range", "crouchYawScale", 50, 100, "%")
    if aa.override_show_fake then
        toggleControl(tankExtra, "Show fake model", "ghost", function(value)
            if settings.antiAim then aa.override_show_fake(value) end
            settings.ghost = value
        end)
    end
    for _, preset in ipairs(tankPresets) do
        tankExtra:new_button(preset.name, function()
            applyChange(function() applyTankPreset(preset) end)
        end)
    end
else
    tankSection:new_label("Anti-Aim API is unavailable in this build.")
end

local function refreshResolverSettings()
    if not settings.resolver then return end
    syncRage(os.clock(), true)
    if solver.fireFor and not settings.linkRage then solver.fireFor(nil,os.clock()) end
    writeResolver(resolverControls[2], resolverModes[settings.resolverMode])
    if resolverControls[4] then
        writeResolver(resolverControls[4], nativeBodyThreshold())
    end
    local _, _, key = currentTarget()
    local now = os.clock()
    adaptResolver(key, now)
    if hasSafePoint then
        for _, record in pairs(records) do syncTargetOverrides(record, now) end
    end
end

local function applyResolverPreset(preset)
    local mode, threshold = settings.resolverMode, settings.resolveAfter
    local safeAfter, duration, safePoint = settings.safeAfter, settings.safeDuration, settings.useSafePoint
    local bodyFallback, recovery = settings.bodyFallback, settings.bodyRecovery
    settings.resolverMode, settings.resolveAfter = preset.mode, preset.resolveAfter
    settings.safeAfter, settings.safeDuration, settings.useSafePoint = preset.safeAfter, preset.duration, true
    settings.bodyFallback = preset.bodyFallback
    settings.bodyRecovery = preset.recovery
    local ok, err = pcall(function()
        if settings.resolver then refreshResolverSettings() else setResolver(true) end
    end)
    if not ok then
        settings.resolverMode, settings.resolveAfter = mode, threshold
        settings.safeAfter, settings.safeDuration, settings.useSafePoint = safeAfter, duration, safePoint
        settings.bodyFallback = bodyFallback
        settings.bodyRecovery = recovery
        pcall(refreshResolverSettings)
        error(err, 0)
    end
end

local loadRecommended
if hasResolver then
    loadRecommended = function() applyResolverPreset(resolverPresets[1]) end
    toggleControl(resolverSection, "Enable Resolver [" .. RESOLVER_KEY .. "]", "resolver", setResolver)
    if hasRage then
        local function linkProfile(value, preset)
            local linked, base, boost = settings.linkRage, settings.baseChance, settings.spreadBoost
            settings.linkRage = value
            if preset then settings.baseChance, settings.spreadBoost = 74, 5 end
            local ok, err = pcall(function()
                if preset then applyResolverPreset(resolverPresets[1])
                else refreshResolverSettings() end
            end)
            if not ok then
                settings.linkRage, settings.baseChance, settings.spreadBoost = linked, base, boost
                pcall(refreshResolverSettings)
                error(err, 0)
            end
        end
        loadRecommended = function() linkProfile(true, true) end
        resolverSection:new_button("Rage + Resolver", function()
            applyChange(loadRecommended)
        end)
        toggleControl(resolverSection, "Link Ragebot to Resolver", "linkRage", linkProfile)
        sliderControl(resolverSection, "Base hitchance", "baseChance", 40, 95, "%", refreshResolverSettings)
        sliderControl(resolverSection, "Spread boost per miss", "spreadBoost", 0, 10, "%", refreshResolverSettings)
    end
    if hasSafePoint then
        local function tuning(label,key,low,high,suffix)
            local handle=resolverExtra:new_slider(label,low,high,solver[key],0,suffix)
            bindControl(handle,function() return solver[key] end,function(value)
                solver[key]=math.clamp(math.floor(value+0.5),low,high)
            end)
        end
        local function option(section,label,key)
            local handle=section:new_toggle(label,solver[key])
            bindControl(handle,function() return solver[key] end,function(value)
                solver[key]=value
                if not value and key~="indicators" then clearFocus(os.clock()) end
            end)
        end
        if entity and entity.get_anim_state then
            option(resolverSection,"Adaptive yaw","enabled")
            settings.astral,settings.astralHold,settings.astralDef=false,true,true
            toggleControl(resolverSection,"Astral resolver","astral",function(value)
                settings.astral=value
                clearFocus(os.clock())
            end)
            toggleControl(resolverExtra,"Astral DT hold","astralHold")
            toggleControl(resolverExtra,"Astral defensive hold","astralDef")
            function solver.astralPreset()
                loadRecommended()
                clearFocus(os.clock())
                solver.enabled,solver.lethal=true,true
                solver.confidence,solver.jitter,solver.memory=72,45,15
                settings.astral,settings.astralHold,settings.astralDef=true,true,true
            end
            tuning("Minimum angle score","confidence",50,100,"")
            tuning("Jitter threshold","jitter",20,110," deg")
            tuning("Angle memory","memory",2,40," s")
        end
        if hasRage and rage.get_damage and entity and entity.get_player_health then
            option(resolverExtra,"Body aim if lethal","lethal")
        end
        option(visualExtra,"Resolver indicators","indicators")
    end
    modeControl(resolverSection, "Resolver mode", "resolverMode", resolverModes, refreshResolverSettings)
    if resolverControls[3] then
        sliderControl(resolverSection, "Angle cycle threshold", "resolveAfter", 1, 5, " shots", refreshResolverSettings)
    end
    if hasSafePoint or resolverControls[4] then
        local thresholdLabel = hasSafePoint and "Safe point threshold" or "Body aim threshold"
        sliderControl(resolverExtra, thresholdLabel, "safeAfter", 1, 5, " shots", refreshResolverSettings)
        local filterLabel = hasSafePoint and "Filter resolver misses" or "Native body aim fallback"
        toggleControl(resolverExtra, filterLabel, "useSafePoint", function(value)
            settings.useSafePoint = value
            refreshResolverSettings()
        end)
    end
    if hasSafePoint then
        sliderControl(resolverExtra, "Body aim fallback (0 = off)", "bodyFallback", 0, 5, " shots", refreshResolverSettings)
        toggleControl(resolverExtra, "Keep safe point briefly after body hit", "bodyRecovery", function(value)
            settings.bodyRecovery = value
            refreshResolverSettings()
        end)
    end
    sliderControl(resolverExtra, "Recovery window", "safeDuration", 1, 8, " s", refreshResolverSettings)
    for _, preset in ipairs(resolverPresets) do
        resolverSection:new_button(preset.name, function()
            applyChange(function() applyResolverPreset(preset) end)
        end)
    end
    resolverExtra:new_button("Reset adaptive history", function()
        applyChange(function()
            clearResolverHistory()
            refreshResolverSettings()
        end)
    end)
else
    resolverSection:new_label("Resolver API is unavailable in this build.")
end

-- A single action in both menu layouts, also applied on load.
function solver.topSet()
    if hasAntiAim then
        settings.motionProfile,settings.respectManual=true,true
        settings.motionLag=solver.canLag
        local ok,err=pcall(applyTankPreset,{profile=6,yaw=45,body=86,cadence=6,air=100,crouch=100})
        if not ok then log(tostring(err)) end
    end
    if loadRecommended and settings.autoTarget~=nil then settings.autoTarget=true end
    solver.resolverTopSet()
end
function solver.resolverTopSet()
    if solver.astralPreset then return solver.astralPreset() end
    if loadRecommended then
        solver.enabled,solver.lethal=true,true
        solver.confidence,solver.jitter,solver.memory=72,45,12
        loadRecommended()
    end
end
if loadRecommended then
    resolverSection:new_button("Resolver top set",function() applyChange(solver.resolverTopSet) end)
end
if hasAntiAim or hasResolver then
    tankExtra:new_button("top set",function() applyChange(solver.topSet) end)
end
if solver.canLag then
    toggleControl(tankExtra,"Moving fake lag","motionLag")
end

local hasDrawing = Drawing and Drawing.new
settings.chinaHat,settings.hatSize,settings.rainbowRim=true,100,true
settings.wings,settings.wingSpan,settings.previewGear,settings.gearMotion=true,100,true,true
toggleControl(visualSection,"China Hat","chinaHat")
sliderControl(visualSection,"Hat size","hatSize",50,165,"%")
toggleControl(visualSection,"RGB rim","rainbowRim")
toggleControl(visualExtra,"Angel wings","wings")
sliderControl(visualExtra,"Wing span","wingSpan",65,145,"%")
toggleControl(visualExtra,"Accessory preview","previewGear")
toggleControl(visualExtra,"Accessory motion","gearMotion")
if hasDrawing then
    settings.keysHud,settings.hudScale=true,100
    settings.gothicTitle,settings.hudSide=true,1
    toggleControl(visualExtra,"Gothic title","gothicTitle")
    modeControl(visualExtra,"HUD side","hudSide",{"Auto","Right","Left"})
    settings.hitHud,settings.missHud,settings.toastTime=true,true,3
    toggleControl(visualSection,"Keybinds","keysHud")
    sliderControl(visualSection,"HUD scale","hudScale",85,130,"%")
    if hasResolver or hasRage then
        toggleControl(visualExtra,"Hit notifications","hitHud")
        toggleControl(visualExtra,"Miss notifications","missHud")
        sliderControl(visualExtra,"Notification time","toastTime",1,7," s")
    end
    toggleControl(visualSection, "Watermark", "hud")
    toggleControl(visualSection, "FPS and ping", "hudDetail")
    toggleControl(visualExtra, "Crosshair indicators", "crosshair")
    toggleControl(visualExtra, "Resolver feedback counters", "resolverFeedback")
else
    visualSection:new_label("Drawing API is unavailable in this build.")
end

-- Both layers belong to Winter menu, independently of the gameplay HUD.
function solver.installWinter()
    if not (ui and ui.is_menu_open and game and Instance and UDim2 and Color3) then return end
    settings.winter=false
    settings.menuDim=58
    settings.flakes=72
    local back,shade,front,seat,head,left,right,fit
    local particles,eyes={},{}
    local lastX,lastY,lastScale,nextPose=nil,nil,nil,0
    local active,elapsed,lastSnow,lastCount=false,0,-1,0
    local function destroy()
        if back then pcall(function() back:Destroy() end) end
        if front then pcall(function() front:Destroy() end) end
        back,shade,front,seat,head,left,right,fit=nil,nil,nil,nil,nil,nil,nil,nil
        particles,eyes={},{}
        lastX,lastY,lastScale,nextPose=nil,nil,nil,0
        active,lastCount,lastSnow=false,0,-1
    end
    solver.removeWinter=destroy
    toggleControl(visualSection,"Winter menu","winter",function(v)
        settings.winter=v
        if not v then destroy() end
    end)
    sliderControl(visualSection,"Background dim","menuDim",0,85,"%")
    sliderControl(visualSection,"Snowflakes","flakes",0,140,"")
    local function screen(name,order)
        local gui=Instance.new("ScreenGui")
        gui.Name=name
        gui.Enabled=false
        gui.IgnoreGuiInset=true
        gui.ResetOnSpawn=false
        gui.DisplayOrder=order
        pcall(function() gui.ScreenInsets=Enum.ScreenInsets.None end)
        local p=game:GetService("Players").LocalPlayer
        gui.Parent=(p and p.FindFirstChildOfClass and p:FindFirstChildOfClass("PlayerGui")) or game:GetService("CoreGui")
        return gui
    end
    local function rect(parent,name,x,y,w,h,tint,z)
        local f=Instance.new("Frame")
        f.Name=name
        f.Active=false
        f.BorderSizePixel=0
        f.BackgroundTransparency=tint and 0 or 1
        if tint then f.BackgroundColor3=tint end
        f.ZIndex=parent==shade and z or (parent==back and z or 10000+z)
        f.Size=UDim2.new(0,w,0,h)
        f.Position=UDim2.new(0,x,0,y)
        f.Parent=parent
        return f
    end
    local function buildSkeleton()
        -- Use the native menu's layer as reference, without changing its properties.
        local order=2147483647
        pcall(function()
            local row=selector._elem.Row
            local root=row:FindFirstAncestorOfClass("ScreenGui")
            if root then order=math.min(order,root.DisplayOrder+1) end
        end)
        front=screen("GothicSkeleton",order)
        pcall(function() front.ZIndexBehavior=Enum.ZIndexBehavior.Global end)
        seat=rect(front,"Seat",0,0,72,80,nil,1)
        seat.AnchorPoint=Vector2.new(.5,1)
        local scale=Instance.new("UIScale")
        scale.Name="Fit"
        scale.Parent=seat
        local palette={
            k=Color3.fromRGB(21,17,33),w=Color3.fromRGB(249,246,255),
            s=Color3.fromRGB(191,185,213),d=Color3.fromRGB(114,105,143),
            v=Color3.fromRGB(147,92,245),p=Color3.fromRGB(216,184,255)
        }
        local function sprite(name,x,y,rows,z)
            local group=rect(seat,name,x,y,#rows[1]*2,#rows*2,nil,z)
            -- Merge identical runs on consecutive rows into a single frame.
            local previous={}
            for i,row in ipairs(rows) do
                local current={}
                local j=1
                while j<=#row do
                    local c=row:sub(j,j)
                    local last=j
                    while row:sub(last+1,last+1)==c do last=last+1 end
                    if palette[c] then
                        local id=c..j.."/"..last
                        local run=previous[id]
                        local w=(last-j+1)*2
                        if run then
                            run.frame.Size=UDim2.new(0,w,0,(i-run.first+1)*2)
                        else
                            local piece=rect(group,"Pixel",(j-1)*2,(i-1)*2,w,2,palette[c],z)
                            run={frame=piece,first=i}
                            if c=="p" and name=="Skull" then eyes[#eyes+1]=piece end
                        end
                        current[id]=run
                    end
                    j=last+1
                end
                previous=current
            end
            return group
        end
        sprite("Ribs",6,40,{
            "............kkkkkk............",
            "...........kswwwwsk...........",
            ".......kkkkkvvvvvvkkkkk.......",
            "......kwwwssppppppsswwwk......",
            ".....kskkkvvvvvvvvvvkkksk.....",
            ".....kwk.kvpkkswkkpvk.kwk.....",
            "....kswk.kvkwwwwwwkvk.kwsk....",
            "....kwk..kkkskswkskkk..kwk....",
            "....kwk...kwwwwwwwwk...kwk....",
            "...kswk...kskkswkksk...kwsk...",
            "...kwk.....kwwwwwwk.....kwk...",
            "...ksk.....kkkswkkk.....ksk...",
            "...kwk......kwwwwk......kwk...",
            "..kswk.......kswk.......kwsk..",
            "..kwk....kkkkswwskkkk....kwk..",
            "..kwk...kwwwskswkswwwk...kwk..",
            ".kswk...ksswwwwwwwwssk...kwsk.",
            ".kwsk....kdsswwwwssdk....kswk.",
            "kwwwwk....kkkksskkkk....kwwwwk",
            "kskskk........kk........kksksk",
            ".k.k......................k.k."
        },3)
        head=sprite("Skull",10,0,{
            "........kkkkkkkkkk........",
            "......kkwwwwwwwwwwkk......",
            "....kkwwwwwwwwwwwwsskk....",
            "...kwwwwwwwwwwwwwwwwssk...",
            "..kwwwwwwwwwwwwwwwwwwssk..",
            "..kwwwwwwwwwwwwwwwwwwssk..",
            ".kwwwwwwwwwwwwwwwwwwwwssk.",
            ".kwwwwwwwwwwwwwwwwwwwwssk.",
            ".kwwwwwwwwwwwwwwwwwwwwssk.",
            ".kwwwskkkkkwwwwkkkkkswssk.",
            ".kwwwkkkkkkkwwkkkkkkkwssk.",
            ".kwwskkvvvkkwwkkvvvkksssk.",
            ".kwwskkvppkkwwkkvppkksssk.",
            ".kwwskkvvvkkwwkkvvvkksssk.",
            "..kwwskkkkkwwwwkkkkksssk..",
            "..kswwsssswwkkwwsssswssk..",
            "...kkwwwwwwkkkkwwwwwskk...",
            ".....ksswwwwwwwwwwssk.....",
            "......kkwwkwwwwkwwkk......",
            ".......kswkwwwwkwsk.......",
            ".......ksswskkswssk.......",
            "........kkkkkkkkkk........"
        },5)
        local leg={
            "..kkkk..",
            ".kwwwsk.",
            ".kssssk.",
            "..kssk..",
            "..kswk..",
            "..kswk..",
            "..kswk..",
            "..kswk..",
            "..kswk..",
            ".kkssk..",
            "kwwwwsk.",
            "ksssdsk.",
            ".kkkkk.."
        }
        left=sprite("Left foot",14,72,leg,4)
        local mirrored={}
        for i,row in ipairs(leg) do mirrored[i]=row:reverse() end
        right=sprite("Right foot",42,72,mirrored,4)
        return scale
    end
    local function sit()
        local ok,x,y=pcall(ui.menu_position)
        if not ok or type(x)~="number" or type(y)~="number" then
            if front then front.Enabled=false end
            return
        end
        local size=shade.AbsoluteSize
        if size.X<80 or size.Y<90 then return end
        if not front then fit=buildSkeleton() end
        local sy=math.max(35,y+61)
        local scale=math.min(1.35,(sy-3)/80,math.max(.65,size.Y/850))
        local sx=math.clamp(x+92,38*scale,size.X-38*scale)
        if lastScale~=scale then fit.Scale=scale lastScale=scale end
        if lastX~=sx or lastY~=sy then
            seat.Position=UDim2.new(0,sx,0,sy)
            lastX,lastY=sx,sy
        end
        if elapsed>=nextPose then
            nextPose=elapsed+1/15
            head.Rotation=-4+math.sin(elapsed*1.5)*3
            local swing=math.sin(elapsed*2.7)*10
            left.Rotation=6+swing
            right.Rotation=-6-swing
            local alpha=elapsed%4.6>4.44 and 1 or .16+.14*math.sin(elapsed*3)
            for _,eye in ipairs(eyes) do eye.BackgroundTransparency=alpha end
        end
        if not front.Enabled then front.Enabled=true end
    end
    local function snow(count)
        for i=#particles+1,count do
            local depth=(i*.618034)%1
            local size=math.floor(1.2+depth*3.6)
            local f=rect(shade,"Flake",0,0,size,size,Color3.fromRGB(233,231,255),2)
            local corner=Instance.new("UICorner")
            corner.CornerRadius=UDim.new(1,0)
            corner.Parent=f
            f.BackgroundTransparency=.77-depth*.62
            particles[i]={f=f,x=(i*.75487766)%1,y=(i*.56984029)%1,speed=.034+.094*depth}
        end
        for i=1,#particles do particles[i].f.Visible=i<=count end
        lastCount=count
    end
    local function update(dt)
        local open=not solver.gothicIntro and ui.is_menu_open()
        if not open then
            if active then
                if back then back.Enabled=false end
                if front then front.Enabled=false end
                active=false
            end
            return
        end
        if not active then
            active=true
            elapsed,lastSnow,nextPose=0,-1,0
        end
        elapsed=elapsed+math.min(.06,math.max(0,dt))
        if settings.winter then
            if not back then
                back=screen("GothicSnow",-100)
                shade=rect(back,"Dim",0,0,0,0,Color3.fromRGB(9,8,17),1)
                shade.Size=UDim2.new(1,0,1,0)
            end
            if not back.Enabled then back.Enabled=true lastSnow=-1 end
            local fade=math.min(1,elapsed/.24)
            shade.BackgroundTransparency=1-settings.menuDim*.01*fade*(2-fade)
            if lastCount~=settings.flakes then snow(settings.flakes) lastSnow=-1 end
            if elapsed-lastSnow>=1/30 then
                local delta=lastSnow<0 and 0 or elapsed-lastSnow
                lastSnow=elapsed
                for i=1,lastCount do
                    local p=particles[i]
                    p.y=(p.y+p.speed*delta)%1
                    p.f.Position=UDim2.new(p.x,math.sin(i+elapsed*1.25)*12,p.y,0)
                end
            end
            if ui.menu_position then sit() end
        end
    end
    solver.winterFrame=function(dt)
        local ok,err=pcall(update,dt)
        if not ok then
            destroy()
            settings.winter=false
            pcall(refreshControls)
            log("Winter menu: "..tostring(err))
        end
    end
end
solver.installWinter()
solver.installWinter=nil

local writeClanTag = (clantag and clantag.set) or client.set_clantag or set_clantag
local writeClanFrames = clantag and clantag.set_frames
local readClanTag = (clantag and clantag.get) or client.get_clantag or get_clantag
local clearClanTag = (clantag and clantag.reset) or client.reset_clantag or reset_clantag
local ownsClanTag = false
local canSetClanTag = writeClanTag or (writeClanFrames and clearClanTag)
local clanFrames, ownedClanFrames = {}, { [""] = true }
local CLAN_FRAME_INTERVAL = 0.18

local function addClanFrame(text)
    clanFrames[#clanFrames + 1] = text
    ownedClanFrames[text] = true
end

for index = 1, #CLAN_TAG do addClanFrame(CLAN_TAG:sub(1, index)) end
for _ = 1, 5 do addClanFrame(CLAN_TAG) end
for index = 2, #CLAN_TAG do addClanFrame(CLAN_TAG:sub(index)) end
for _ = 1, 4 do addClanFrame("") end

local function setClanTag(enabled)
    if enabled then
        if not ownsClanTag then
            if writeClanFrames then
                writeClanFrames(clanFrames, CLAN_FRAME_INTERVAL)
            else
                writeClanTag(CLAN_TAG, "typewriter", CLAN_FRAME_INTERVAL)
            end
            ownsClanTag = true
        end
    elseif ownsClanTag then
        if not readClanTag or ownedClanFrames[readClanTag()] then
            if clearClanTag then clearClanTag() else writeClanTag("", "static") end
        end
        ownsClanTag = false
    end
    settings.clanTag = enabled
end

if canSetClanTag then toggleControl(visualExtra, "Clan tag", "clanTag", setClanTag) end

local function findNativePeek()
    if not ui or not ui.list or not ui.reference then return nil end
    local paths = ui.list()
    if type(paths) ~= "table" then return nil end
    for _, path in ipairs(paths) do
        if type(path) == "string" then
            local plain = path:gsub("%s*%[[^%]]+%]%s*$", "")
            local leaf = plain:match("([^>]+)$")
            leaf = leaf and leaf:match("^%s*(.-)%s*$") or ""
            local label = leaf:lower()
            local peek = label == "peek assist" or label == "auto peek" or label == "quick peek assist"
            if peek then
                local flag = path:match("%[([^%]]+)%]%s*$")
                local ok, ref = pcall(ui.reference, flag or plain)
                if flag and (not ok or not ref) then ok, ref = pcall(ui.reference, plain) end
                if ok and ref and type(ref:get()) == "boolean" then return ref end
            end
        end
    end
end

local function optionalRead(fn,...)
    if type(fn) ~= "function" then return nil end
    local ok,value = pcall(fn,...)
    if ok then return value end
end

local function compactName(value)
    return tostring(value or ""):lower():gsub("[^%w]","")
end

local fireNames = {autofire=true,automaticfire=true,autoshoot=true,automaticshoot=true,
    automaticshooting=true,autoshooting=true}
-- Work on large menus in bounded slices. Publish only complete snapshots.
function solver.slice()
    local n,start=0,os.clock()
    return function()
        n=n+1
        if n>48 or (n>4 and os.clock()-start>.00065) then
            coroutine.yield()
            n,start=1,os.clock()
        end
    end
end
solver.canSlice=coroutine and coroutine.create and coroutine.yield and coroutine.resume and coroutine.status
local function discoverFire(chunk)
    local pause=chunk and solver.slice()
    if not ui or not ui.reference then return end
    local list = optionalRead(ui.list)
    if type(list) ~= "table" then return end
    local best, score = nil,0
    local function consider(path, flag)
        if pause then pause() end
        if type(path) ~= "string" then return end
        local plain = path:gsub("%s*%[[^%]]+%]%s*$","")
        local label = compactName(plain:match("([^>/]+)$"))
        local key = flag or path:match("%[([^%]]+)%]%s*$")
        local id = compactName(key)
        local full = compactName(plain) .. id
        if full:find("legit",1,true) or full:find("triggerbot",1,true) then return end
        local combat = full:find("rage",1,true) or full:find("combat",1,true) or full:find("aimbot",1,true)
        local match = fireNames[label] or fireNames[id]
        if not match and combat then
            for suffix in pairs(fireNames) do
                if id:sub(-#suffix) == suffix then match=true break end
            end
        end
        if not match then return end
        local rank = combat and 2 or 1
        if rank <= score then return end
        local ref = key and optionalRead(ui.reference,key)
        if not ref or type(optionalRead(ref.get,ref)) ~= "boolean" then ref=optionalRead(ui.reference,plain) end
        if ref and type(optionalRead(ref.get,ref))=="boolean" and ref.set then best,score=ref,rank end
    end
    for _,path in ipairs(list) do consider(path) if score==2 then return best end end
    for path in pairs(list.paths or {}) do consider(path) if score==2 then return best end end
    for flag in pairs(list.flags or {}) do consider(flag,flag) if score==2 then return best end end
    return best
end

-- Release only a native Auto Fire toggle that this script switched on.
local fireRef, ownedFire, nextLookup = nil,nil,0
local function syncFire(now)
    if not aimUsers.jump and not aimUsers.peek and not solver.fireKey then
        if ownedFire then
            local ref=ownedFire
            ownedFire=nil
            if optionalRead(ref.get,ref)==true then pcall(ref.set,ref,false) end
        end
        return
    end
    if not fireRef and (aimUsers.jump or aimUsers.peek) then nextLookup=math.min(nextLookup,now+.25) end
    if not fireRef and now >= nextLookup then
        nextLookup=now+((aimUsers.jump or aimUsers.peek) and .25 or 2)
        if solver.canSlice then
            solver.fireSearch=solver.fireSearch or coroutine.create(discoverFire)
            solver.scanFire()
        else fireRef=optionalRead(discoverFire) end
    end
    local ref=fireRef
    if not ref then return end
    local value=optionalRead(ref.get,ref)
    if value==false then
        ownedFire=ref
        pcall(ref.set,ref,true)
    elseif value==nil then
        fireRef=nil
    end
end

function solver.scanFire()
    local job=solver.fireSearch
    local ok,ref=coroutine.resume(job,true)
    if not ok or coroutine.status(job)=="dead" then
        solver.fireSearch=nil
        if ok then fireRef=ref end
    end
end
if hasResolver and hasRage and ui and ui.list and ui.reference then
    settings.autoTarget=true
    function solver.fireFor(key,now)
        if not settings.autoTarget or not settings.linkRage or not settings.resolver
            or solver.stopped or (key and (optionalRead(ui.is_menu_open) or optionalRead(input and input.is_typing))) then
            key=nil
        end
        if solver.fireKey~=key then
            solver.fireKey=key
            syncFire(now)
        elseif key and not fireRef and now>=nextLookup then
            syncFire(now)
        end
    end
    toggleControl(resolverSection,"Auto Fire on target","autoTarget",function(value)
        settings.autoTarget=value
        if not value then solver.fireFor(nil,os.clock()) end
    end)
end

local function requestAim(source, enabled)
    if aimUsers[source] == enabled then return end
    aimUsers[source] = enabled
    local now=os.clock()
    syncRage(now,settings.resolver)
    syncFire(now)
end

local function inAir(state)
    return state=="InAir" or state=="Jumping" or state=="Freefall" or state=="Falling"
end

local function isScout(value)
    local name=compactName(value)
    return name=="scout" or name=="ssg08" or name=="ssg8" or name=="weaponscout"
        or name=="weaponssg08" or name=="scoutssg08" or name=="ssg08scout"
end

local function scoutReady(player,info)
    local gun=optionalRead(weapon and weapon.get_active)
    if type(gun)~="table" or (not gun.name and not gun.id) then gun=optionalRead(client.get_weapon) end
    local name,id,ammo
    if type(gun)=="table" then
        if gun.is_reloading==true then return false end
        name,id,ammo=gun.name,gun.id,tonumber(gun.ammo)
    elseif type(gun)=="string" then name=gun end
    if not name and type(id)~="string" then
        name=optionalRead(entity.get_player_weapon_name,player) or (info and info.weapon_name)
    end
    if not (isScout(name) or isScout(id)) then return false end
    if ammo==nil then ammo=tonumber(optionalRead(weapon and weapon.get_ammo)) end
    return (ammo==nil or ammo>0) and optionalRead(weapon and weapon.is_reloading)~=true
end

local function shouldJump()
    if not settings.jumpScout or (ui and ui.is_menu_open and ui.is_menu_open())
        or (input and input.is_typing and input.is_typing()) then return false end
    local player=entity.get_local_player()
    if not player then return false end
    local info=optionalRead(entity.get_info,player)
    if optionalRead(entity.is_alive,player)==false or (info and info.is_alive==false) then return false end
    local air=info and (info.is_in_air==true or inAir(info.state))
    if not air and movement then
        local grounded=optionalRead(movement.is_grounded,player)
        if grounded==nil then grounded=optionalRead(movement.is_grounded) end
        air=grounded==false or inAir(optionalRead(movement.get_state,player))
    end
    return air==true and scoutReady(player,info)
end

local nextJumpCheck=0
local function sampleJump()
    local active=shouldJump()
    requestAim("jump",active)
    if not active then nextJumpCheck=0 return end
    local now=os.clock()
    if now<nextJumpCheck then return end
    nextJumpCheck=now+0.05
    for index=5,7 do
        local control=resolverControls[index]
        if control and control.applied~=nil and optionalRead(control.read)~=control.applied then
            pcall(control.write,control.applied)
        end
    end
    syncFire(now)
end

local canJump = hasRage and entity and entity.get_local_player and (entity.get_info or movement)
    and (entity.get_info or entity.get_player_weapon_name or client.get_weapon or (weapon and weapon.get_active))
if canJump then
    toggleControl(peekSection,"Jump Scout","jumpScout",function(value)
        settings.jumpScout = value
        if not value then requestAim("jump",false) end
    end)
    sliderControl(peekSection,"Air hitchance","jumpChance",0,95,"%",function()
        if aimUsers.jump then syncRage(os.clock(),settings.resolver) end
    end)
    if resolverControls[7] then
        sliderControl(peekSection,"Air min damage","jumpDamage",1,100," dmg",function()
            if aimUsers.jump then syncRage(os.clock(),settings.resolver) end
        end)
    end
    peekSection:new_label("SSG 08  /  0% allows low-chance shots.")
else
    peekSection:new_label("Jump Scout requires weapon and movement APIs.")
end

local peekBind = peekSection:new_keybind("Peek bind [Left Alt]", "Hold", PEEK_KEY)
-- AI Peek adapted from the supplied dreamkall v2 module.
local dreamPaint, dreamShutdown
function solver.peekHeld()
    local value=optionalRead(peekBind.get,peekBind)
    if value==true or optionalRead(peekBind.is_active,peekBind)==true then return true end
    local key=optionalRead(peekBind.get_key,peekBind) or peekBind.key
    if type(key)~="string" or key=="" then key=PEEK_KEY end
    return optionalRead(input and input.is_key_down,key)==true
end
local function installDreamPeek()

    local sharedState = {}
    local vector = positionVector
    local peekTime = globals and type(globals.realtime)=="function" and globals.realtime or os.clock
    local playersService = game:GetService("Players")
    local workspaceService = game:GetService("Workspace")
    local runServiceService = game:GetService("RunService")
    local localPlayer = playersService.LocalPlayer
    local enabledCtrl = peekSection:new_toggle("AI Peek", true)
    solver.peekControl=enabledCtrl
    local distanceCtrl = peekSection:new_slider("Max peek distance", 3, 22, 10, 0, " st")
    local stepCtrl = peekSection:new_slider("Scan step", 1, 4, 1, 0, " st")
    local minDmgCtrl = peekSection:new_slider("Min damage", 1, 100, 15, 0, " dmg")
    local headOnlyCtrl = peekSection:new_toggle("Head only", true)
    local wallbangPeekCtrl = peekSection:new_toggle("Wallbang peek (rage.get_damage)", true)
    local predictMoveCtrl = peekExtra:new_toggle("Predict enemy movement", true)
    local edgeRefineCtrl = peekExtra:new_toggle("Binary edge refine", true)
    local waitDtShotCtrl = peekExtra:new_toggle("Wait for DT 2nd shot", true)
    local counterStrafeCtrl = peekExtra:new_toggle("Counter-strafe brake", true)
    local radialScanCtrl = peekExtra:new_toggle("360° radial scan (8 dirs)", true)
    local dtTeleportCtrl = peekExtra:new_toggle("DT teleport on retreat", true)
    local showRangeCtrl = peekExtra:new_toggle("Show 3D anchor & line", true)
    local chimeraPeekColorColor = peekExtra:new_colorpicker("AI Peek color", Color3.fromRGB(174, 92, 255))
    local fdBrakeState = {
        cleaned = false,
        phase = "idle",
        wasHeld = false,
        origin = nil,
        dest = nil,
        eyeOffset = Vector3.new(0, 1.5, 0),
        eyeHeight = 4.5,
        destEyeY = nil,
        nextScan = 0,
        nextOutCheck = 0,
        lostTargetCount = 0,
        deadline = 0,
        fired = false,
        firstShotTime = nil,
        brakeUntil = 0,
        stuckSince = nil,
        outStuckSince = nil,
        arrivedAt = nil,
        targetName = "",
        targetPlr = nil,
        targetOrigPos = nil,
        hitPoint = nil,
        isPredTarget = false,
        scanJob = nil,
        outCharFilter = nil,
        retreatStart = 0,
        teleported = false,
        wepTrack = { id = nil, ammo = nil, nextFireAt = 0 },
        waitReason = nil,
    }
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.RespectCanCollide = true
    local rayParams2 = RaycastParams.new()
    rayParams2.FilterType = Enum.RaycastFilterType.Exclude
    rayParams2.RespectCanCollide = true
    local tbl = {}
    for i = 1, 16 do
        local iCopyCalcCalc = (i - 1) * (math.pi * 2 / 16)
        tbl[i] = { math.cos(iCopyCalcCalc), math.sin(iCopyCalcCalc) }
    end
    local ringTbl = {
        ring = {},
        rangeRing = {},
        box = {},
        line = Drawing.new("Line"),
        dot = Drawing.new("Circle"),
        shotLine = Drawing.new("Line"),
        shotDot = Drawing.new("Circle"),
        label = Drawing.new("Text"),
    }
    for i = 1, 16 do
        local lineDraw = Drawing.new("Line")
        lineDraw.Thickness = 1.6
        lineDraw.Color = Color3.fromRGB(177, 108, 255)
        lineDraw.Visible = false
        ringTbl.ring[i] = lineDraw
    end
    for i = 1, 16 do
        local lineDraw = Drawing.new("Line")
        lineDraw.Thickness = 1.1
        lineDraw.Transparency = 0.35
        lineDraw.Color = Color3.fromRGB(174, 92, 255)
        lineDraw.Visible = false
        ringTbl.rangeRing[i] = lineDraw
    end
    for i = 1, 12 do
        local lineDraw = Drawing.new("Line")
        lineDraw.Thickness = 1.5
        lineDraw.Color = Color3.fromRGB(174, 92, 255)
        lineDraw.Visible = false
        ringTbl.box[i] = lineDraw
    end
    ringTbl.line.Thickness = 1.8
    ringTbl.line.Color = Color3.fromRGB(193, 128, 255)
    ringTbl.line.Visible = false
    ringTbl.dot.Radius = 4
    ringTbl.dot.Filled = true
    ringTbl.dot.NumSides = 16
    ringTbl.dot.Color = Color3.fromRGB(193, 128, 255)
    ringTbl.dot.Visible = false
    ringTbl.shotLine.Thickness = 1.6
    ringTbl.shotLine.Color = Color3.fromRGB(174, 92, 255)
    ringTbl.shotLine.Visible = false
    ringTbl.shotDot.Radius = 3.5
    ringTbl.shotDot.Filled = true
    ringTbl.shotDot.NumSides = 12
    ringTbl.shotDot.Color = Color3.fromRGB(174, 92, 255)
    ringTbl.shotDot.Visible = false
    ringTbl.label.Size = 14
    ringTbl.label.Center = true
    ringTbl.label.Outline = true
    ringTbl.label.Color = Color3.fromRGB(225, 197, 255)
    ringTbl.label.Visible = false

    local function doNew(arg1)
        return Vector3.new(arg1.X, 0, arg1.Z)
    end

    local function helperFn(playerHealth)
        return type(playerHealth) == "number" and playerHealth == playerHealth and math.abs(playerHealth) < math.huge
    end

    local function doGetLocalPlayer()
        local localPlayer2 = entity and entity.get_local_player and entity.get_local_player()
        if not localPlayer2 or not entity.is_alive(localPlayer2) then
            return nil
        end
        local character = localPlayer and localPlayer.Character
        local rootPart = character and character:FindFirstChild("HumanoidRootPart")
        local pos = (rootPart and rootPart.Position) or (entity.get_player_position and entity.get_player_position(localPlayer2))
        if not pos then
            return nil
        end
        local playerVelocity = (entity.get_player_velocity and entity.get_player_velocity(localPlayer2)) or (rootPart and rootPart.AssemblyLinearVelocity) or Vector3.zero
        return localPlayer2, character, pos, playerVelocity
    end

    local function updateKeysDown()
        if fdBrakeState.virt and fdBrakeState.keysDown then
            for key, keysDownItem in pairs(fdBrakeState.keysDown) do
                if keysDownItem then
                    pcall(function() fdBrakeState.virt:SendKey(false, Enum.KeyCode[key], false) end)
                end
            end
        end
        fdBrakeState.keysDown = {}
    end

    local function updateKeysDown2(tbl2)
        if not fdBrakeState.virt then
            pcall(function()
                fdBrakeState.virt = game:GetService("UserInputService"):CreateVirtualInput()
            end)
        end
        if not fdBrakeState.virt then
            fdBrakeState.waitReason = "INPUT UNAVAILABLE"
            return
        end
        fdBrakeState.keysDown = fdBrakeState.keysDown or {}
        for _, item in ipairs({ "W", "A", "S", "D" }) do
            local cond = tbl2[item] == true
            local cond2 = fdBrakeState.keysDown[item] == true
            if cond ~= cond2 then
                pcall(function() fdBrakeState.virt:SendKey(cond, Enum.KeyCode[item], false) end)
                fdBrakeState.keysDown[item] = cond or nil
            end
        end
    end

    local function updatePhase()
        fdBrakeState.wasHeld = false
        fdBrakeState.phase = "idle"
        fdBrakeState.origin = nil
        fdBrakeState.dest = nil
        fdBrakeState.destEyeY = nil
        fdBrakeState.fired = false
        fdBrakeState.firstShotTime = nil
        fdBrakeState.brakeUntil = 0
        fdBrakeState.stuckSince = nil
        fdBrakeState.outStuckSince = nil
        fdBrakeState.arrivedAt = nil
        fdBrakeState.nextOutCheck = 0
        fdBrakeState.lostTargetCount = 0
        fdBrakeState.targetName = ""
        fdBrakeState.targetPlr = nil
        fdBrakeState.targetOrigPos = nil
        fdBrakeState.hitPoint = nil
        fdBrakeState.isPredTarget = false
        fdBrakeState.scanJob = nil
        fdBrakeState.outCharFilter = nil
        fdBrakeState.retreatStart = 0
        fdBrakeState.teleported = false
        sharedState.aiPeekActive = false
        sharedState.aiPeekPhase = "idle"
        updateKeysDown()
    end

    local function updatePhase2(now)
        fdBrakeState.phase = "scan"
        fdBrakeState.dest = nil
        fdBrakeState.destEyeY = nil
        fdBrakeState.fired = false
        fdBrakeState.firstShotTime = nil
        fdBrakeState.brakeUntil = 0
        fdBrakeState.stuckSince = nil
        fdBrakeState.outStuckSince = nil
        fdBrakeState.arrivedAt = nil
        fdBrakeState.nextOutCheck = 0
        fdBrakeState.lostTargetCount = 0
        fdBrakeState.targetName = ""
        fdBrakeState.targetPlr = nil
        fdBrakeState.targetOrigPos = nil
        fdBrakeState.hitPoint = nil
        fdBrakeState.isPredTarget = false
        fdBrakeState.scanJob = nil
        fdBrakeState.outCharFilter = nil
        fdBrakeState.retreatStart = 0
        fdBrakeState.teleported = false
        fdBrakeState.nextScan = now + 0.05
        updateKeysDown()
    end

    local function doRaycast(arg1, arg2)
        rayParams.FilterDescendantsInstances = arg2 and { arg2 } or {}
        local raycast = workspaceService:Raycast(arg1 + Vector3.new(0, 1.5, 0), Vector3.new(0, -8, 0), rayParams)
        return raycast and raycast.Position.Y or (arg1.Y - 2.5)
    end

    local function doGetPlayerHitboxPosition(getLocalPlayerRes, arg2, arg3)
        local raycastRes = doRaycast(arg2, arg3)
        if not fdBrakeState.floorY then
            fdBrakeState.floorY = raycastRes
        end
        local playerHitboxPosition = entity.get_player_hitbox_position(getLocalPlayerRes, "head")
        fdBrakeState.eyeOffset = (playerHitboxPosition and (playerHitboxPosition - arg2).Magnitude <= 6.5) and (playerHitboxPosition - arg2) or Vector3.new(0, (raycastRes + 4.5) - arg2.Y, 0)
        fdBrakeState.eyeHeight = math.clamp((arg2.Y + fdBrakeState.eyeOffset.Y) - raycastRes, 2.2, 5.5)
    end

    local function doGetPlayers(arg1)
        local tbl2 = {}
        if arg1 then
            tbl2[1] = arg1
        end
        for _, item in ipairs(playersService:GetPlayers()) do
            if item.Character and item.Character ~= arg1 then
                tbl2[#tbl2 + 1] = item.Character
            end
        end
        return tbl2
    end

    local function checkRaycast(vec3, calcVal, arg3)
        rayParams.FilterDescendantsInstances = arg3
        local floorY = fdBrakeState.floorY or vec3.Y
        local newRes = doNew(calcVal - vec3)
        if newRes.Magnitude > 0.2 then
            local raycast = workspaceService:Raycast(Vector3.new(vec3.X, floorY + 2.5, vec3.Z), newRes, rayParams)
            if raycast then
                return false, nil, true
            end
        end
        local raycast2 = workspaceService:Raycast(Vector3.new(calcVal.X, floorY + 3.0, calcVal.Z), Vector3.new(0, -7.0, 0), rayParams)
        if not raycast2 then
            return false, nil, false
        end
        if math.abs(raycast2.Position.Y - floorY) > 3.5 then
            return false, nil, false
        end
        return true, raycast2.Position.Y, false
    end

    local function doNew2(playerHitboxPosition, playerVelocity, num, cond)
        if typeof(playerVelocity) ~= "Vector3" or num <= 0 then
            return Vector3.zero
        end
        local newRes = doNew(playerVelocity)
        if newRes.Magnitude < 3.5 and math.abs(playerVelocity.Y) < 4.0 then
            return Vector3.zero
        end
        local yCalcCalc = (math.abs(playerVelocity.Y) >= 4.0) and (playerVelocity.Y * num - 0.5 * 23.0 * num * num) or 0
        local vec3 = Vector3.new(newRes.X * num, math.clamp(yCalcCalc, -5.0, 5.0), newRes.Z * num)
        if vec3.Magnitude < 0.1 then
            return Vector3.zero
        end
        if vec3.Magnitude > 7.5 then
            vec3 = vec3.Unit * 7.5
        end
        if cond then
            rayParams.FilterDescendantsInstances = cond
            local raycast = workspaceService:Raycast(playerHitboxPosition, vec3, rayParams)
            if raycast then
                local maxVal = math.max(0, (raycast.Position - playerHitboxPosition).Magnitude - 0.85)
                vec3 = vec3.Unit * maxVal
            end
        end
        return vec3
    end

    local function doGetEnemies(arg1, arg2, arg3, getPlayersRes)
        local tbl2 = {}
        local enemies = entity and entity.get_enemies and entity.get_enemies()
        if type(enemies) ~= "table" then
            return tbl2
        end
        local num = 0
        if predictMoveCtrl:get() then
            local latency = (client and client.latency and client.latency()) or 0.04
            num = math.clamp(latency * 0.5 + 0.14, 0.08, 0.28)
        end
        local pos = arg3 and arg3.CFrame.Position or arg2
        local lookVec = arg3 and arg3.CFrame.LookVector or Vector3.new(0, 0, -1)
        local getPlayerInfo = entity and (entity.get_player_info or entity.get_info)
        for _, enemy in ipairs(enemies) do
            if enemy ~= arg1 and entity.is_alive(enemy) then
                local playerHitboxPosition = entity.get_player_hitbox_position(enemy, "head")
                if playerHitboxPosition then
                    local magnitude = (playerHitboxPosition - arg2).Magnitude
                    if magnitude > 1 and magnitude <= 260 then
                        local playerVelocity = (entity.get_player_velocity and entity.get_player_velocity(enemy)) or Vector3.zero
                        local playerHitboxPosition2 = entity.get_player_hitbox_position(enemy, "chest")
                        local playerHitboxPosition3 = entity.get_player_hitbox_position(enemy, "pelvis")
                        local playerName = (entity.get_player_name and entity.get_player_name(enemy)) or "Enemy"
                        local char = nil
                        if type(getPlayerInfo) == "function" then
                            local ok, res = pcall(getPlayerInfo, enemy)
                            if ok and type(res) == "table" then
                                char = res.character or res.model
                            end
                        end
                        if not char and playerName ~= "" then
                            local childInst = playersService:FindFirstChild(playerName)
                            if childInst and childInst.Character then
                                char = childInst.Character
                            end
                        end
                        local playerHitboxPositionCopyCalc = playerHitboxPosition - pos
                        local dot = playerHitboxPositionCopyCalc:Dot(lookVec)
                        local magnitude2 = (playerHitboxPositionCopyCalc - lookVec * math.max(0, dot)).Magnitude
                        if dot < 0 then
                            magnitude2 = magnitude2 + 200
                        end
                        local playerHealth = (entity.get_player_health and entity.get_player_health(enemy)) or 100
                        tbl2[#tbl2 + 1] = {
                            plr = enemy,
                            char = char,
                            dist = magnitude,
                            rayDist = magnitude2,
                            hp = helperFn(playerHealth) and playerHealth or 100,
                            vel = playerVelocity,
                            rawHead = playerHitboxPosition,
                            head = playerHitboxPosition,
                            rawChest = playerHitboxPosition2,
                            chest = playerHitboxPosition2,
                            predChest = nil,
                            pelvis = playerHitboxPosition3,
                            isMoving = false,
                            shift = Vector3.zero,
                            name = playerName,
                        }
                    end
                end
            end
        end
        table.sort(tbl2, function(arg12, arg22) return arg12.rayDist < arg22.rayDist end)
        if num > 0 and #tbl2 > 0 then
            local cond = getPlayersRes or doGetPlayers(localPlayer and localPlayer.Character)
            for i = 1, math.min(3, #tbl2) do
                local tbl2Item = tbl2[i]
                local new2Res = doNew2(tbl2Item.rawHead, tbl2Item.vel, num, cond)
                tbl2Item.shift = new2Res
                tbl2Item.isMoving = new2Res.Magnitude > 0.55
                tbl2Item.head = tbl2Item.rawHead + new2Res
                tbl2Item.predChest = tbl2Item.rawChest and (tbl2Item.rawChest + new2Res) or nil
            end
        end
        return tbl2
    end

    local function checkRaycast2(arg1, listItem)
        local calcVal = listItem - arg1
        if calcVal.Magnitude < 0.05 then
            return true
        end
        return workspaceService:Raycast(arg1, calcVal, rayParams2) == nil
    end

    local function doNew3(vec3, list3)
        local minDmgVal = minDmgCtrl:get()
        local headOnlyVal = headOnlyCtrl:get()
        local predictMoveVal = predictMoveCtrl:get()
        local num, val, val2, isEnabled = 0, nil, nil, false
        for i = 1, math.min(2, #list3) do
            local entry = list3[i]
            local num2, rawHead, isEnabled2 = 0, entry.rawHead, false
            local newRes = doNew(entry.rawHead - vec3)
            local unitDir = newRes.Magnitude > 0.01 and Vector3.new(-newRes.Z, 0, newRes.X).Unit or Vector3.new(1, 0, 0)
            if checkRaycast2(vec3, entry.rawHead) then
                num2, rawHead = 100, entry.rawHead
            else
                local list = {
                    entry.rawHead + Vector3.new(0, 0.58, 0),
                    entry.rawHead + unitDir * 0.55,
                    entry.rawHead - unitDir * 0.55,
                }
                for _, listItem in ipairs(list) do
                    if checkRaycast2(vec3, listItem) then
                        num2, rawHead = 100, listItem
                        break
                    end
                end
                if num2 < minDmgVal and predictMoveVal and entry.isMoving then
                    if checkRaycast2(vec3, entry.head) then
                        num2, rawHead, isEnabled2 = 100, entry.head, true
                    elseif checkRaycast2(vec3, entry.head + Vector3.new(0, 0.50, 0)) then
                        num2, rawHead, isEnabled2 = 100, entry.head + Vector3.new(0, 0.50, 0), true
                    end
                end
            end
            local cond = entry.hp <= 78
            if (not headOnlyVal or cond) and num2 < minDmgVal and not (num2 > 0 and num2 >= entry.hp) then
                local maxVal = cond and math.max(entry.hp + 25, 95) or 60
                if entry.chest and checkRaycast2(vec3, entry.chest) then
                    num2, rawHead, isEnabled2 = math.max(num2, maxVal), entry.chest, false
                elseif entry.pelvis and checkRaycast2(vec3, entry.pelvis) then
                    num2, rawHead, isEnabled2 = math.max(num2, maxVal), entry.pelvis, false
                elseif predictMoveVal and entry.isMoving and entry.predChest and checkRaycast2(vec3, entry.predChest) then
                    num2, rawHead, isEnabled2 = math.max(num2, maxVal), entry.predChest, true
                end
            end
            if (num2 >= minDmgVal or (num2 > 0 and num2 >= entry.hp)) and num2 > num then
                num = num2
                val = entry
                val2 = rawHead
                isEnabled = isEnabled2
            end
        end
        return num, val, val2, isEnabled
    end

    local function doGetDamage(vec3, entry4)
        if not entry4 or not wallbangPeekCtrl:get() or not rage or type(rage.get_damage) ~= "function" then
            return 0, nil
        end
        local minDmgVal = minDmgCtrl:get()
        local headOnlyVal = headOnlyCtrl:get()
        local num, rawHead = 0, entry4.rawHead
        local ok, res = pcall(rage.get_damage, vec3, entry4.plr, "head")
        if ok and helperFn(res) and res > num then
            num, rawHead = res, entry4.rawHead
        end
        if (not headOnlyVal or entry4.hp <= 78) and num < minDmgVal and not (num > 0 and num >= entry4.hp) then
            local ok2, result = pcall(rage.get_damage, vec3, entry4.plr, "chest")
            if ok2 and helperFn(result) and result > num then
                num, rawHead = result, entry4.chest or entry4.rawHead
            end
        end
        return num, rawHead
    end

    local function doNew4(arg1, entry2, calcVal2, entry, entry3Item, entry4, arg7, arg8, scanJob, arg10)
        local calcVal2Copy, entryCopy, entry3ItemCopy, arg8Copy = calcVal2, entry, entry3Item, arg8
        local maxD = scanJob.maxD
        local step = scanJob.step
        local minDmg = scanJob.minDmg
        if not arg10 and edgeRefineCtrl:get() and entry > 0.75 then
            local cond = entry <= 1.01 and 0.25 or math.max(0.4, entry - step)
            local condCopy, entryCopy2 = cond, entry
            for _ = 1, 2 do
                local condCopyCopyCalcCalc = (condCopy + entryCopy2) * 0.5
                local calcVal = arg1 + entry2 * condCopyCopyCalcCalc
                local raycastRes, val = checkRaycast(arg1, calcVal, scanJob.charFilter)
                if raycastRes then
                    local new3Res, val2, val3, val4 = doNew3(Vector3.new(calcVal.X, val + fdBrakeState.eyeHeight, calcVal.Z), scanJob.enemies)
                    if val2 and (new3Res >= minDmg or (new3Res > 0 and new3Res >= val2.hp)) then
                        entryCopy2 = condCopyCopyCalcCalc
                        calcVal2Copy = calcVal
                        entryCopy = condCopyCopyCalcCalc
                        entry3ItemCopy = val
                        arg7 = val3 or arg7
                        arg8Copy = val4
                    else
                        condCopy = condCopyCopyCalcCalc
                    end
                else
                    condCopy = condCopyCopyCalcCalc
                end
            end
        end
        local minVal = math.min(maxD, entryCopy + 0.55)
        if minVal > entryCopy + 0.05 then
            local calcVal = arg1 + entry2 * minVal
            local raycastRes, val = checkRaycast(arg1, calcVal, scanJob.charFilter)
            if raycastRes then
                local vec3 = Vector3.new(calcVal.X, val + fdBrakeState.eyeHeight, calcVal.Z)
                if arg10 then
                    local getDamageRes, val2 = doGetDamage(vec3, entry4)
                    if getDamageRes >= minDmg or (getDamageRes > 0 and getDamageRes >= entry4.hp) then
                        calcVal2Copy = calcVal
                        entry3ItemCopy = val
                        arg7 = val2 or arg7
                    end
                else
                    local new3Res, val2, val3, val4 = doNew3(vec3, scanJob.enemies)
                    if val2 and (new3Res >= minDmg or (new3Res > 0 and new3Res >= val2.hp)) then
                        calcVal2Copy = calcVal
                        entry3ItemCopy = val
                        arg7 = val3 or arg7
                        arg8Copy = val4
                    end
                end
            end
        end
        return calcVal2Copy, entry4, arg7, entry3ItemCopy + fdBrakeState.eyeHeight, arg8Copy
    end

    local function doNew5(getLocalPlayerRes, arg2, arg3, camera, now)
        local scanJob = fdBrakeState.scanJob
        if not scanJob or (now - scanJob.startedAt) >= 0.14 or scanJob.done then
            if scanJob and scanJob.done and now < scanJob.restartAt then
                return nil
            end
            local getPlayersRes = doGetPlayers(arg2)
            local getEnemiesRes = doGetEnemies(getLocalPlayerRes, arg3, camera, getPlayersRes)
            if #getEnemiesRes == 0 then
                fdBrakeState.scanJob = nil
                return nil
            end
            local newRes = doNew(camera.CFrame.RightVector)
            if newRes.Magnitude < 0.01 then
                return nil
            end
            newRes = newRes.Unit
            local vec3 = Vector3.new(-newRes.Z, 0, newRes.X)
            local list = radialScanCtrl:get() and {
                newRes,
                -newRes,
                (newRes + vec3).Unit,
                (-newRes + vec3).Unit,
                (newRes - vec3).Unit,
                (-newRes - vec3).Unit,
                vec3,
                -vec3,
            } or { newRes, -newRes }
            local distanceVal = distanceCtrl:get()
            local maxVal = math.max(1, stepCtrl:get())
            local tbl2 = {}
            if maxVal > 1 and distanceVal >= 1 then
                tbl2[#tbl2 + 1] = 1.0
            end
            for i = maxVal, distanceVal, maxVal do
                tbl2[#tbl2 + 1] = i
            end
            if #tbl2 == 0 or tbl2[#tbl2] < distanceVal - 0.25 then
                tbl2[#tbl2 + 1] = distanceVal
            end
            scanJob = {
                enemies = getEnemiesRes,
                charFilter = getPlayersRes,
                dirs = list,
                dists = tbl2,
                blockedDir = {},
                standCache = {},
                maxD = distanceVal,
                step = maxVal,
                minDmg = minDmgCtrl:get(),
                dIdx = 1,
                dirIdx = 1,
                pass = 1,
                startedAt = now,
                done = false,
                restartAt = 0,
            }
            fdBrakeState.scanJob = scanJob
        end
        rayParams2.FilterDescendantsInstances = scanJob.charFilter
        local cond = wallbangPeekCtrl:get() and rage and type(rage.get_damage) == "function"
        local clockTime = os.clock()
        local num, num2 = 0, 0
        while not scanJob.done and num < 12 and (os.clock() - clockTime) < 0.0012 do
            if scanJob.pass == 2 and num2 >= 2 then
                break
            end
            local dIdx, dirIdx = scanJob.dIdx, scanJob.dirIdx
            local entry = scanJob.dists[dIdx]
            local entry2 = scanJob.dirs[dirIdx]
            scanJob.dirIdx = dirIdx + 1
            if scanJob.dirIdx > #scanJob.dirs then
                scanJob.dirIdx = 1
                scanJob.dIdx = dIdx + 1
                if scanJob.dIdx > #scanJob.dists then
                    if scanJob.pass == 1 and cond and scanJob.enemies[1] then
                        scanJob.pass = 2
                        scanJob.dIdx = (scanJob.dists[1] == 1.0 and #scanJob.dists > 1) and 2 or 1
                        scanJob.dirIdx = 1
                    else
                        scanJob.done = true
                        scanJob.restartAt = now + 0.025
                    end
                end
            end
            if not scanJob.blockedDir[dirIdx] then
                local dIdxCopyCalcCalc = dIdx * 16 + dirIdx
                local entry3 = scanJob.standCache[dIdxCopyCalcCalc]
                local raycastRes, entry3Item, calcVal
                if entry3 == nil then
                    calcVal = arg3 + entry2 * entry
                    local val
                    raycastRes, entry3Item, val = checkRaycast(arg3, calcVal, scanJob.charFilter)
                    if val then
                        scanJob.blockedDir[dirIdx] = true
                        scanJob.standCache[dIdxCopyCalcCalc] = false
                    elseif raycastRes then
                        scanJob.standCache[dIdxCopyCalcCalc] = { calcVal, entry3Item }
                    else
                        scanJob.standCache[dIdxCopyCalcCalc] = false
                    end
                elseif entry3 then
                    raycastRes, calcVal, entry3Item = true, entry3[1], entry3[2]
                end
                if raycastRes then
                    num = num + 1
                    local vec3 = Vector3.new(calcVal.X, entry3Item + fdBrakeState.eyeHeight, calcVal.Z)
                    if scanJob.pass == 1 then
                        local new3Res, val, val2, val3 = doNew3(vec3, scanJob.enemies)
                        if val then
                            fdBrakeState.scanJob = nil
                            return doNew4(arg3, entry2, calcVal, entry, entry3Item, val, val2, val3, scanJob, false)
                        end
                    elseif scanJob.pass == 2 and (entry >= 2 or dIdx == #scanJob.dists) then
                        local entry4 = scanJob.enemies[1]
                        if entry4 then
                            num2 = num2 + 1
                            local getDamageRes, val = doGetDamage(vec3, entry4)
                            if getDamageRes >= scanJob.minDmg or (getDamageRes > 0 and getDamageRes >= entry4.hp) then
                                fdBrakeState.scanJob = nil
                                return doNew4(arg3, entry2, calcVal, entry, entry3Item, entry4, val, false, scanJob, true)
                            end
                        end
                    end
                end
            end
        end
        return nil
    end

    local function checkDot(camera, arg2, arg3, arg4, now, arg6, arg7)
        local newRes = doNew(arg4 - arg2)
        local magnitude = newRes.Magnitude
        local newRes2 = doNew(camera.CFrame.RightVector)
        local newRes3 = doNew(camera.CFrame.LookVector)
        if newRes2.Magnitude < 0.01 or newRes3.Magnitude < 0.01 then
            updateKeysDown()
            return true
        end
        newRes2, newRes3 = newRes2.Unit, newRes3.Unit
        local newRes4 = doNew(arg3)
        local magnitude2 = newRes4.Magnitude
        local cond = arg6 or (arg7 and 0.35 or 0.55)
        if magnitude <= cond then
            if arg7 then
                if magnitude2 > 2.4 then
                    local unitDir = newRes4.Unit
                    local dot, dot2 = unitDir:Dot(newRes2), unitDir:Dot(newRes3)
                    local tbl2 = {}
                    if math.abs(dot2) > 0.30 * math.abs(dot) then
                        tbl2[dot2 > 0 and "S" or "W"] = true
                    end
                    if math.abs(dot) > 0.30 * math.abs(dot2) then
                        tbl2[dot > 0 and "A" or "D"] = true
                    end
                    updateKeysDown2(tbl2)
                    return false
                end
                updateKeysDown()
                return true
            end
            if counterStrafeCtrl:get() and magnitude2 > 3.2 and fdBrakeState.brakeUntil == 0 then
                fdBrakeState.brakeUntil = now + 0.06
            end
            if now < fdBrakeState.brakeUntil then
                if magnitude2 > 0.5 then
                    local unitDir = newRes4.Unit
                    local dot, dot2 = unitDir:Dot(newRes2), unitDir:Dot(newRes3)
                    local tbl2 = {}
                    if math.abs(dot2) > 0.45 * math.abs(dot) then
                        tbl2[dot2 > 0 and "S" or "W"] = true
                    end
                    if math.abs(dot) > 0.45 * math.abs(dot2) then
                        tbl2[dot > 0 and "A" or "D"] = true
                    end
                    updateKeysDown2(tbl2)
                    return false
                end
            end
            updateKeysDown()
            return true
        end
        fdBrakeState.brakeUntil = 0
        if arg7 and magnitude < 1.2 and magnitude2 > 10.5 then
            local unitDir = newRes4.Unit
            local dot, dot2 = unitDir:Dot(newRes2), unitDir:Dot(newRes3)
            local tbl2 = {}
            if math.abs(dot2) > 0.35 * math.abs(dot) then
                tbl2[dot2 > 0 and "S" or "W"] = true
            end
            if math.abs(dot) > 0.35 * math.abs(dot2) then
                tbl2[dot > 0 and "A" or "D"] = true
            end
            updateKeysDown2(tbl2)
            return false
        end
        local unitDir2 = newRes.Unit
        local dot3, dot4 = unitDir2:Dot(newRes2), unitDir2:Dot(newRes3)
        local cond2 = (arg7 and magnitude < 2.2) and 0.22 or 0.35
        local tbl3 = {}
        if math.abs(dot4) > cond2 * math.abs(dot3) then
            tbl3[dot4 > 0 and "W" or "S"] = true
        end
        if math.abs(dot3) > cond2 * math.abs(dot4) then
            tbl3[dot3 > 0 and "D" or "A"] = true
        end
        updateKeysDown2(tbl3)
        return false
    end
    local list2 = {
        { 1, 2 },
        { 2, 3 },
        { 3, 4 },
        { 4, 1 },
        { 5, 6 },
        { 6, 7 },
        { 7, 8 },
        { 8, 5 },
        { 1, 5 },
        { 2, 6 },
        { 3, 7 },
        { 4, 8 },
    }

    local function resetVisShown()
        if not fdBrakeState.visShown then
            return
        end
        fdBrakeState.visShown = false
        for i = 1, 16 do
            ringTbl.ring[i].Visible = false
            ringTbl.rangeRing[i].Visible = false
        end
        for i = 1, 12 do
            ringTbl.box[i].Visible = false
        end
        ringTbl.line.Visible = false
        ringTbl.dot.Visible = false
        ringTbl.shotLine.Visible = false
        ringTbl.shotDot.Visible = false
        ringTbl.label.Visible = false
    end

    local function drawFromRgb(arg1)
        if not showRangeCtrl:get() or not fdBrakeState.origin or not arg1 or not render or type(render.world_to_screen) ~= "function" then
            resetVisShown()
            return
        end
        fdBrakeState.visShown = true
        local chimeraPeekColorVal = (chimeraPeekColorColor and chimeraPeekColorColor:get()) or Color3.fromRGB(174, 92, 255)
        local floorYCalc = (fdBrakeState.floorY or (fdBrakeState.origin.Y - 2.5)) + 0.08
        local vec3 = Vector3.new(fdBrakeState.origin.X, floorYCalc, fdBrakeState.origin.Z)
        local num = 1.6
        local distanceVal = distanceCtrl:get()
        local tbl2, tbl3 = {}, {}
        for i = 1, 16 do
            local tblItem = tbl[i]
            local tblItemItem, tblItemItem2 = tblItem[1], tblItem[2]
            local worldToScreen, onScreen, val = render.world_to_screen(vec3 + Vector3.new(tblItemItem * num, 0, tblItemItem2 * num))
            tbl2[i] = val and vector(worldToScreen, onScreen) or nil
            local worldToScreen2, onScreen2, val2 = render.world_to_screen(vec3 + Vector3.new(tblItemItem * distanceVal, 0, tblItemItem2 * distanceVal))
            tbl3[i] = val2 and vector(worldToScreen2, onScreen2) or nil
        end
        for i = 1, 16 do
            local iCopyCalcCalc = (i % 16) + 1
            local tbl2Item, tbl2Item2 = tbl2[i], tbl2[iCopyCalcCalc]
            if tbl2Item and tbl2Item2 then
                ringTbl.ring[i].From = tbl2Item
                ringTbl.ring[i].To = tbl2Item2
                ringTbl.ring[i].Color = chimeraPeekColorVal
                ringTbl.ring[i].Visible = true
            else
                ringTbl.ring[i].Visible = false
            end
            local tbl3Item, tbl3Item2 = tbl3[i], tbl3[iCopyCalcCalc]
            if tbl3Item and tbl3Item2 then
                ringTbl.rangeRing[i].From = tbl3Item
                ringTbl.rangeRing[i].To = tbl3Item2
                ringTbl.rangeRing[i].Color = chimeraPeekColorVal
                ringTbl.rangeRing[i].Visible = true
            else
                ringTbl.rangeRing[i].Visible = false
            end
        end
        local worldToScreen3, onScreen3, val3 = render.world_to_screen(vec3)
        if val3 and fdBrakeState.dest then
            local worldToScreen, onScreen, val = render.world_to_screen(Vector3.new(fdBrakeState.dest.X, floorYCalc, fdBrakeState.dest.Z))
            if val then
                ringTbl.line.From = vector(worldToScreen3, onScreen3)
                ringTbl.line.To = vector(worldToScreen, onScreen)
                ringTbl.line.Color = chimeraPeekColorVal
                ringTbl.line.Visible = true
                ringTbl.dot.Position = vector(worldToScreen, onScreen)
                ringTbl.dot.Color = chimeraPeekColorVal
                ringTbl.dot.Visible = true
            else
                ringTbl.line.Visible = false
                ringTbl.dot.Visible = false
            end
        else
            ringTbl.line.Visible = false
            ringTbl.dot.Visible = false
        end
        if fdBrakeState.dest then
            local x, floorYCalcCopy, z = fdBrakeState.dest.X, floorYCalc, fdBrakeState.dest.Z
            local num2, num3 = 1.3, 5.2
            local list = {
                Vector3.new(x - num2, floorYCalcCopy, z - num2),
                Vector3.new(x + num2, floorYCalcCopy, z - num2),
                Vector3.new(x + num2, floorYCalcCopy, z + num2),
                Vector3.new(x - num2, floorYCalcCopy, z + num2),
                Vector3.new(x - num2, floorYCalcCopy + num3, z - num2),
                Vector3.new(x + num2, floorYCalcCopy + num3, z - num2),
                Vector3.new(x + num2, floorYCalcCopy + num3, z + num2),
                Vector3.new(x - num2, floorYCalcCopy + num3, z + num2),
            }
            local tbl4 = {}
            for i = 1, 8 do
                local worldToScreen, onScreen, val = render.world_to_screen(list[i])
                tbl4[i] = val and vector(worldToScreen, onScreen) or nil
            end
            for i = 1, 12 do
                local list2Item = list2[i]
                local tbl4Item, tbl4Item2 = tbl4[list2Item[1]], tbl4[list2Item[2]]
                if tbl4Item and tbl4Item2 then
                    ringTbl.box[i].From = tbl4Item
                    ringTbl.box[i].To = tbl4Item2
                    ringTbl.box[i].Color = chimeraPeekColorVal
                    ringTbl.box[i].Visible = true
                else
                    ringTbl.box[i].Visible = false
                end
            end
        else
            for i = 1, 12 do
                ringTbl.box[i].Visible = false
            end
        end
        if fdBrakeState.dest and fdBrakeState.hitPoint then
            local worldToScreen, onScreen, val = render.world_to_screen(Vector3.new(fdBrakeState.dest.X, fdBrakeState.destEyeY or (fdBrakeState.dest.Y + fdBrakeState.eyeOffset.Y), fdBrakeState.dest.Z))
            local worldToScreen2, onScreen2, val2 = render.world_to_screen(fdBrakeState.hitPoint)
            if val and val2 then
                local col = fdBrakeState.isPredTarget and Color3.fromRGB(221, 175, 255) or chimeraPeekColorVal
                ringTbl.shotLine.From = vector(worldToScreen, onScreen)
                ringTbl.shotLine.To = vector(worldToScreen2, onScreen2)
                ringTbl.shotLine.Color = col
                ringTbl.shotLine.Visible = true
                ringTbl.shotDot.Position = vector(worldToScreen2, onScreen2)
                ringTbl.shotDot.Color = col
                ringTbl.shotDot.Visible = true
            else
                ringTbl.shotLine.Visible = false
                ringTbl.shotDot.Visible = false
            end
        else
            ringTbl.shotLine.Visible = false
            ringTbl.shotDot.Visible = false
        end
        if val3 then
            ringTbl.label.Position = vector(worldToScreen3, onScreen3 - 18)
            ringTbl.label.Text = string.format("AI PEEK [%s | %dst]%s%s", fdBrakeState.waitReason or string.upper(fdBrakeState.phase), distanceVal, fdBrakeState.targetName ~= "" and (" -> " .. fdBrakeState.targetName) or "", fdBrakeState.isPredTarget and " [PRED]" or "")
            ringTbl.label.Visible = true
        else
            ringTbl.label.Visible = false
        end
    end

    local function doGetActive()
        if not weapon or type(weapon.get_active) ~= "function" then
            return nil, false, 0.25, 0.30, false
        end
        local ok, res = pcall(weapon.get_active)
        if not ok or type(res) ~= "table" then
            return nil, true, 0.25, 0.30, false
        end
        local strVal = tostring(res.id or res.name or "")
        local lowerStr = string.lower(strVal .. " " .. tostring(res.name or "") .. " " .. tostring(res.type or res.category or ""))
        if strVal == "" or string.find(lowerStr, "knife", 1, true) or string.find(lowerStr, "melee", 1, true) or string.find(lowerStr, "grenade", 1, true) or string.find(lowerStr, "molotov", 1, true) or string.find(lowerStr, "smoke", 1, true) or string.find(lowerStr, "flash", 1, true) or string.find(lowerStr, "decoy", 1, true) or string.find(lowerStr, "hegrenade", 1, true) or string.find(lowerStr, "c4", 1, true) or string.find(lowerStr, "bomb", 1, true) then
            return strVal, true, 0.25, 0.30, false
        end
        local num, isEnabled = 0, false
        if type(weapon.get_info) == "function" then
            local ok2, result = pcall(weapon.get_info, res.id or res.name)
            if ok2 and type(result) == "table" then
                if type(result.fire_rate) == "number" and result.fire_rate > 0 then
                    num = result.fire_rate
                end
                isEnabled = result.can_double_tap == true
            end
        end
        local matchRes = string.find(lowerStr, "scout", 1, true) or string.find(lowerStr, "ssg", 1, true)
        local matchRes2 = string.find(lowerStr, "awp", 1, true)
        local numCopy = matchRes and (num > 0.2 and num or 1.25) or (matchRes2 and (num > 0.2 and num or 1.45) or (num > 0.05 and num or 0.25))
        local cond = matchRes and 0.85 or (matchRes2 and 0.90 or 0.30)
        return strVal, false, numCopy, cond, isEnabled
    end

    local function doIsDtActive(arg1)
        local _, val, val2, _, val3 = doGetActive()
        if val then
            return
        end
        local isDtCharged = val3 and rage and type(rage.is_dt_active) == "function" and rage.is_dt_active() and type(rage.is_dt_charged) == "function" and rage.is_dt_charged()
        local cond = isDtCharged and 0.08 or val2
        fdBrakeState.wepTrack.nextFireAt = math.max(fdBrakeState.wepTrack.nextFireAt or 0, arg1 + cond)
    end

    local function checkGetAmmo(now)
        local getActiveRes, val, val2, val3 = doGetActive()
        local val4 = nil
        if weapon and type(weapon.get_ammo) == "function" then
            local ok, res = pcall(weapon.get_ammo)
            if ok and type(res) == "number" then
                val4 = res
            end
        end
        local isEnabled = false
        if weapon and type(weapon.is_reloading) == "function" then
            local ok, res = pcall(weapon.is_reloading)
            if ok and res == true then
                isEnabled = true
            end
        end
        local wepTrack = fdBrakeState.wepTrack
        if getActiveRes ~= wepTrack.id then
            wepTrack.id = getActiveRes
            wepTrack.ammo = val4
            if not val and getActiveRes ~= nil and getActiveRes ~= "" then
                wepTrack.nextFireAt = math.max(wepTrack.nextFireAt or 0, now + val3)
            end
        elseif type(val4) == "number" and type(wepTrack.ammo) == "number" and val4 < wepTrack.ammo and not isEnabled then
            doIsDtActive(now)
        end
        wepTrack.ammo = val4
        if val then
            return false, "NO GUN"
        end
        if isEnabled then
            return false, "RELOAD"
        end
        if type(val4) == "number" and val4 <= 0 then
            return false, "NO AMMO"
        end
        local cond = (val2 >= 0.8) and 0.12 or 0.05
        if now < (wepTrack.nextFireAt or 0) - cond then
            local maxVal = math.max(0.1, (wepTrack.nextFireAt or 0) - now)
            local boltStr = (val2 >= 0.8) and "BOLT" or "CD"
            return false, string.format("%s %.1fs", boltStr, maxVal)
        end
        return true, nil
    end

    local function doIsActive()
        if fdBrakeState.cleaned then
            return
        end
        local cond=solver.peekHeld()
        if not cond and fdBrakeState.phase=="idle" then
            fdBrakeState.wasHeld=false
            return
        end
        local getLocalPlayerRes, val, val2, val3 = doGetLocalPlayer()
        local camera = workspaceService.CurrentCamera
        if not enabledCtrl:get() or not getLocalPlayerRes or not camera then
            if fdBrakeState.phase ~= "idle" then
                updatePhase()
            end
            resetVisShown()
            return
        end
        local isNot = cond and not fdBrakeState.wasHeld
        fdBrakeState.wasHeld = cond
        local now = peekTime()
        local getAmmoRes, val4 = checkGetAmmo(now)
        if isNot and fdBrakeState.phase == "idle" then
            fdBrakeState.floorY = nil
            doGetPlayerHitboxPosition(getLocalPlayerRes, val2, val)
            fdBrakeState.origin = val2
            fdBrakeState.phase = "scan"
            fdBrakeState.nextScan = 0
            fdBrakeState.fired = false
            fdBrakeState.firstShotTime = nil
            fdBrakeState.stuckSince = nil
            fdBrakeState.outStuckSince = nil
            fdBrakeState.arrivedAt = nil
            fdBrakeState.nextOutCheck = 0
            fdBrakeState.lostTargetCount = 0
            fdBrakeState.waitReason = nil
        end
        sharedState.aiPeekActive = fdBrakeState.phase ~= "idle"
        sharedState.aiPeekPhase = fdBrakeState.phase
        if fdBrakeState.phase == "scan" then
            if not cond then
                updatePhase()
                resetVisShown()
                return
            end
            if not getAmmoRes then
                fdBrakeState.waitReason = val4
                fdBrakeState.dest = nil
                fdBrakeState.hitPoint = nil
            else
                fdBrakeState.waitReason = nil
                doGetPlayerHitboxPosition(getLocalPlayerRes, val2, val)
                local new5Res, val5, val6, val7, val8 = doNew5(getLocalPlayerRes, val, fdBrakeState.origin, camera, now)
                if new5Res and val5 then
                    fdBrakeState.dest = new5Res
                    fdBrakeState.destEyeY = val7
                    fdBrakeState.targetPlr = val5.plr
                    fdBrakeState.targetName = val5.name or ""
                    fdBrakeState.targetOrigPos = val5.rawHead
                    fdBrakeState.hitPoint = val6
                    fdBrakeState.isPredTarget = val8 == true
                    fdBrakeState.outCharFilter = doGetPlayers(val)
                    fdBrakeState.phase = "out"
                    fdBrakeState.deadline = now + math.max(0.85, (new5Res - val2).Magnitude / 12 + 0.4)
                    fdBrakeState.nextOutCheck = now + 0.04
                    fdBrakeState.lostTargetCount = 0
                    fdBrakeState.stuckSince = nil
                    fdBrakeState.outStuckSince = nil
                    fdBrakeState.arrivedAt = nil
                    checkDot(camera, val2, val3, fdBrakeState.dest, now, 0.55)
                end
            end
        elseif fdBrakeState.phase == "out" then
            fdBrakeState.waitReason = nil
            if fdBrakeState.firstShotTime and not fdBrakeState.fired and (now - fdBrakeState.firstShotTime) >= 0.11 then
                fdBrakeState.fired = true
            end
            local cond2 = (not getAmmoRes) and (val4 == "RELOAD" or val4 == "NO AMMO" or val4 == "NO GUN")
            if fdBrakeState.targetPlr then
                if not entity.is_alive(fdBrakeState.targetPlr) then
                    cond2 = true
                elseif fdBrakeState.targetOrigPos then
                    local playerHitboxPosition = entity.get_player_hitbox_position(fdBrakeState.targetPlr, "head")
                    if not playerHitboxPosition or (playerHitboxPosition - fdBrakeState.targetOrigPos).Magnitude > 10 then
                        cond2 = true
                    end
                end
            end
            if cond and not fdBrakeState.fired and not cond2 and fdBrakeState.targetPlr and now >= fdBrakeState.nextOutCheck then
                fdBrakeState.nextOutCheck = now + 0.04
                local playerHitboxPosition = entity.get_player_hitbox_position(fdBrakeState.targetPlr, "head")
                if not playerHitboxPosition then
                    fdBrakeState.lostTargetCount = fdBrakeState.lostTargetCount + 1
                else
                    local playerHitboxPosition2 = entity.get_player_hitbox_position(fdBrakeState.targetPlr, "chest")
                    local playerHitboxPosition3 = entity.get_player_hitbox_position(fdBrakeState.targetPlr, "pelvis")
                    local playerVelocity = (entity.get_player_velocity and entity.get_player_velocity(fdBrakeState.targetPlr)) or Vector3.zero
                    local playerHealth = (entity.get_player_health and entity.get_player_health(fdBrakeState.targetPlr)) or 100
                    local char = nil
                    if fdBrakeState.targetName ~= "" then
                        local childInst = playersService:FindFirstChild(fdBrakeState.targetName)
                        if childInst and childInst.Character then
                            char = childInst.Character
                        end
                    end
                    local magnitude = doNew(fdBrakeState.dest - val2).Magnitude
                    local latency = (client and client.latency and client.latency()) or 0.04
                    local clampedVal = predictMoveCtrl:get() and math.clamp(magnitude / 20 + latency * 0.5 + 0.03, 0.05, 0.24) or 0
                    local outCharFilter = fdBrakeState.outCharFilter or doGetPlayers(val)
                    fdBrakeState.outCharFilter = outCharFilter
                    rayParams2.FilterDescendantsInstances = outCharFilter
                    local new2Res = clampedVal > 0 and doNew2(playerHitboxPosition, playerVelocity, clampedVal, outCharFilter) or Vector3.zero
                    local list = {
                        {
                            plr = fdBrakeState.targetPlr,
                            char = char,
                            hp = helperFn(playerHealth) and playerHealth or 100,
                            rawHead = playerHitboxPosition,
                            head = playerHitboxPosition + new2Res,
                            chest = playerHitboxPosition2,
                            predChest = playerHitboxPosition2 and (playerHitboxPosition2 + new2Res) or nil,
                            pelvis = playerHitboxPosition3,
                            isMoving = new2Res.Magnitude > 0.55,
                            name = fdBrakeState.targetName,
                        },
                    }
                    local vec3 = Vector3.new(fdBrakeState.dest.X, fdBrakeState.destEyeY or (val2.Y + fdBrakeState.eyeOffset.Y), fdBrakeState.dest.Z)
                    local _, listItem, val5, isEnabled = doNew3(vec3, list)
                    local _, val6, val7, isEnabled2 = nil, nil, nil, false
                    if not listItem then
                        _, val6, val7, isEnabled2 = doNew3(val2 + fdBrakeState.eyeOffset, list)
                    end
                    if not listItem and not val6 and wallbangPeekCtrl:get() then
                        local getDamageRes, val8 = doGetDamage(vec3, list[1])
                        local minDmgVal = minDmgCtrl:get()
                        if getDamageRes >= minDmgVal or (getDamageRes > 0 and getDamageRes >= list[1].hp) then
                            listItem, val5, isEnabled = list[1], val8, false
                        end
                    end
                    if listItem or val6 then
                        fdBrakeState.lostTargetCount = 0
                        fdBrakeState.hitPoint = val5 or val7 or fdBrakeState.hitPoint
                        fdBrakeState.isPredTarget = (isEnabled or isEnabled2) == true
                        fdBrakeState.targetOrigPos = playerHitboxPosition
                    else
                        fdBrakeState.lostTargetCount = fdBrakeState.lostTargetCount + 1
                    end
                end
                if fdBrakeState.lostTargetCount >= 2 then
                    cond2 = true
                end
            end
            if not fdBrakeState.arrivedAt then
                if doNew(val3).Magnitude < 1.2 and doNew(fdBrakeState.dest - val2).Magnitude > 0.9 then
                    fdBrakeState.outStuckSince = fdBrakeState.outStuckSince or now
                    if (now - fdBrakeState.outStuckSince) > 0.25 then
                        cond2 = true
                    end
                else
                    fdBrakeState.outStuckSince = nil
                end
            end
            if not cond or fdBrakeState.fired or cond2 or now >= fdBrakeState.deadline then
                fdBrakeState.phase = "return"
                fdBrakeState.brakeUntil = 0
                fdBrakeState.stuckSince = nil
                fdBrakeState.outStuckSince = nil
                fdBrakeState.arrivedAt = nil
                fdBrakeState.retreatStart = now
                fdBrakeState.teleported = false
                fdBrakeState.deadline = now + math.max(1.25, (val2 - fdBrakeState.origin).Magnitude / 8 + 0.65)
            else
                local dotRes = checkDot(camera, val2, val3, fdBrakeState.dest, now, 0.55)
                if dotRes then
                    fdBrakeState.arrivedAt = fdBrakeState.arrivedAt or now
                    if fdBrakeState.lostTargetCount >= 1 then
                        fdBrakeState.phase = "return"
                        fdBrakeState.brakeUntil = 0
                        fdBrakeState.stuckSince = nil
                        fdBrakeState.outStuckSince = nil
                        fdBrakeState.arrivedAt = nil
                        fdBrakeState.retreatStart = now
                        fdBrakeState.teleported = false
                        fdBrakeState.deadline = now + math.max(1.25, (val2 - fdBrakeState.origin).Magnitude / 8 + 0.65)
                    else
                        fdBrakeState.deadline = math.min(fdBrakeState.deadline, fdBrakeState.arrivedAt + 0.24)
                    end
                end
            end
        elseif fdBrakeState.phase == "return" then
            if dtTeleportCtrl:get() == true and fdBrakeState.fired and not fdBrakeState.teleported and (now - fdBrakeState.retreatStart) >= 0.06 then
                if aa and type(aa.force_teleport) == "function" and rage and type(rage.is_dt_active) == "function" and rage.is_dt_active() then
                    fdBrakeState.teleported = true
                    pcall(aa.force_teleport)
                end
            end
            local magnitude = doNew(fdBrakeState.origin - val2).Magnitude
            if doNew(val3).Magnitude < 0.8 and magnitude > 0.5 then
                fdBrakeState.stuckSince = fdBrakeState.stuckSince or now
            else
                fdBrakeState.stuckSince = nil
            end
            if now >= fdBrakeState.deadline or (fdBrakeState.stuckSince and (now - fdBrakeState.stuckSince) > 0.38) or checkDot(camera, val2, val3, fdBrakeState.origin, now, 0.35, true) then
                if cond then
                    updatePhase2(now)
                else
                    updatePhase()
                end
            end
        end
    end
    local function step()
        if (input and input.is_typing and input.is_typing()) or (ui and ui.is_menu_open and ui.is_menu_open()) then
            if fdBrakeState.phase ~= "idle" then updatePhase() resetVisShown() end
        else
            doIsActive()
        end
        solver.peekMoving=fdBrakeState.phase~="idle"
        if hasRage then requestAim("peek", fdBrakeState.phase == "out") end
    end
    local function runPeekStep()
        if fdBrakeState.cleaned then return end
        local ok, err = pcall(step)
        if not ok then
            updatePhase()
            resetVisShown()
            solver.peekMoving=false
            pcall(requestAim,"peek",false)
            log("AI Peek: " .. tostring(err))
        end
    end
    local lastRender=os.clock()
    local ok,connection=pcall(function()
        return runServiceService.RenderStepped:Connect(function()
            lastRender=os.clock()
            runPeekStep()
        end)
    end)
    local renderSteppedConn=ok and connection
    dreamPaint = function()
        if fdBrakeState.cleaned then return end
        if not ok or os.clock()-lastRender>.12 then runPeekStep() end
        if not fdBrakeState.origin then
            if fdBrakeState.visShown then resetVisShown() end
        elseif os.clock()>=(fdBrakeState.drawAt or 0) then
            fdBrakeState.drawAt=os.clock()+.016
            pcall(drawFromRgb, workspaceService.CurrentCamera)
        end
    end
    onPeekShot = function()
        if fdBrakeState.cleaned then
            return
        end
        doIsDtActive(peekTime())
        if fdBrakeState.phase ~= "out" then
            return
        end
        local isDtShifting = waitDtShotCtrl:get() == true and rage and type(rage.is_dt_active) == "function" and rage.is_dt_active() and type(rage.is_dt_shifting) == "function" and rage.is_dt_shifting()
        if isDtShifting and not fdBrakeState.firstShotTime then
            fdBrakeState.firstShotTime = peekTime()
        else
            fdBrakeState.fired = true
        end
    end
    dreamShutdown = function()
        fdBrakeState.cleaned = true
        if renderSteppedConn then
            pcall(function() renderSteppedConn:Disconnect() end)
        end
        updatePhase()
        requestAim("peek",false)
        for i = 1, 16 do
            pcall(function() ringTbl.ring[i]:Destroy() end)
            pcall(function() ringTbl.rangeRing[i]:Destroy() end)
        end
        for i = 1, 12 do
            pcall(function() ringTbl.box[i]:Destroy() end)
        end
        pcall(function() ringTbl.line:Destroy() end)
        pcall(function() ringTbl.dot:Destroy() end)
        pcall(function() ringTbl.shotLine:Destroy() end)
        pcall(function() ringTbl.shotDot:Destroy() end)
        pcall(function() ringTbl.label:Destroy() end)
    end
end
local dreamReady = false
if game and RaycastParams and Enum and Vector3 and Color3 and hasDrawing and entity and entity.get_enemies then
    local ok, err = pcall(installDreamPeek)
    dreamReady = ok
    if not ok then log("AI Peek initialization: " .. tostring(err)) end
end
local peekHold = { down = false }

local function releaseNativePeek()
    local ref = peekHold.owned
    if ref and ref:get() == true then ref:set(false) end
    peekHold.owned = nil
end

local function updateNativePeek(held)
    if not held or not settings.nativePeekHold then
        releaseNativePeek()
        peekHold.down = false
        return
    end
    if peekHold.down then return end
    peekHold.down = true
    local ref = findNativePeek()
    if not ref then
        log("Native Peek Assist was not found in ui.list.")
        return
    end
    if not ref:get() then
        ref:set(true)
        if ref:get() == true then peekHold.owned = ref end
    end
end

if not dreamReady then
toggleControl(peekExtra, "Hold native Peek Assist", "nativePeekHold", function(value)
    settings.nativePeekHold = value
    if not value then releaseNativePeek() end
end)

peekExtra:new_button("Toggle native Peek Assist", function()
    local ok, enabled = pcall(function()
        local ref = findNativePeek()
        if not ref then return nil end
        local value = not ref:get()
        peekHold.owned = nil
        ref:set(value)
        return value
    end)
    if not ok then log(tostring(enabled))
    elseif enabled == nil then log("Native Peek Assist was not found in ui.list.")
    else log(enabled and "Native Peek Assist on." or "Native Peek Assist off.") end
end)

end
local hasPosition = entity and entity.get_local_player and entity.get_player_position
local peekTrace = (trace and (trace.line or trace.trace_line)) or client.trace_line
local canPeek = not dreamReady and hasPosition and hasRage and peekTrace and Vector3 and game
    and entity.is_alive and (entity.get_enemies or entity.get_players) and entity.get_player_hitbox_position
if canPeek then
    toggleControl(peekSection, "AI Peek", "aiPeek")
    sliderControl(peekSection, "Max strafe", "peekRange", 2, 10, " studs")
    sliderControl(peekSection, "Shot window", "peekWait", 150, 1000, " ms")
    peekSection:new_label("Hold Alt to scan. Release to cancel. One peek per hold.")
else
    settings.aiPeek = false
end
if not dreamReady and hasDrawing and hasPosition then
    toggleControl(peekExtra, "Enable Peek Guide", "peek")
    toggleControl(peekExtra, "World marker", "peekMarker")
    toggleControl(peekExtra, "Distance below crosshair", "peekDistance")
    peekSection:new_label("The bind also marks your return point when the guide is on.")
end

local featureBinds = {
    { key = TANK_KEY, apply = function() setAntiAim(not settings.antiAim) end },
    { key = RESOLVER_KEY, apply = function() setResolver(not settings.resolver) end },
}
if input and input.on_key_press then
    for _, bind in ipairs(featureBinds) do
        bind.registered = pcall(input.on_key_press, bind.key, function() bind.requested = true end)
    end
end

local function readFeatureBinds()
    local typing = input and input.is_typing and input.is_typing()
    for _, bind in ipairs(featureBinds) do
        local pressed = bind.requested
        bind.requested = false
        if not bind.registered and input and input.is_key_down then
            local down = input.is_key_down(bind.key) == true
            pressed = down and not bind.down
            bind.down = down
        end
        if pressed and not typing then applyChange(bind.apply) end
    end
end

local drawings = {}
local WHITE, DIM, BLACK
if hasDrawing then WHITE, DIM, BLACK = rgb(255, 255, 255), rgb(174, 174, 174), rgb(0, 0, 0) end
local function overlay(kind, px, py, width, height, tint, value, centered)
    if not hasDrawing then return nil end
    local draw = Drawing.new(kind)
    draw.Visible = false
    draw.ZIndex = 95
    draw.Color = tint
    if kind == "Text" then
        draw.Font = 0
        draw.Outline = true
        draw.Center = centered == true
        draw.Text = value or ""
    elseif kind == "Square" then
        draw.Filled = true
    end
    local item = { draw = draw, kind = kind, x = px, y = py, w = width, h = height, text = value }
    drawings[#drawings + 1] = item
    return item
end

local function setOverlay(item, visible, alpha)
    if not item then return end
    if item.visible ~= visible then
        item.draw.Visible = visible
        item.visible = visible
    end
    if visible and item.alpha ~= alpha then
        item.draw.Transparency = alpha
        item.alpha = alpha
    end
end

local function setText(item, value)
    if item and item.text ~= value then
        item.draw.Text = value
        item.text = value
    end
end

local function positionOverlay(item, px, py, scale)
    if not item then return end
    local x, y = px + item.x * scale, py + item.y * scale
    if item.px ~= x or item.py ~= y then
        item.draw.Position = positionVector(x, y)
        item.px, item.py = x, y
    end
    if item.scale ~= scale then
        if item.kind == "Text" then
            item.draw.Size = math.max(9, math.floor(item.w * scale + 0.5))
        elseif item.kind == "Square" then
            item.draw.Size = positionVector(item.w * scale, item.h * scale)
            item.draw.Rounding = item.sharp and 0 or math.min(item.h * scale / 2, 5)
        elseif item.kind == "Circle" then
            item.draw.Radius = item.w * scale
        end
        item.scale = scale
    end
end

local watermark = {}
local indicator = {
    overlay("Text", -56, -10, 23, 0, WHITE, "‹", true),
    overlay("Text", 56, -10, 23, 0, WHITE, "›", true),
    overlay("Text", 0, 24, 15, 0, WHITE, CROSSHAIR_TITLE, true),
    overlay("Text", 0, 44, 11, 0, DIM, "", true),
    overlay("Text", 0, 59, 10, 0, DIM, "", true),
    overlay("Text", 0, 74, 10, 0, DIM, "", true),
}
local originRing = overlay("Circle", 0, 0, 9, 0, WHITE)
local originText = overlay("Text", 0, 12, 12, 0, WHITE, "PEEK ORIGIN", true)
local peekPlate = canPeek and overlay("Square", -112, 88, 224, 24, BLACK)
local peekLine = canPeek and overlay("Square", 0, 110, 30, 2, WHITE)
local distanceText = overlay("Text", 0, 91, 12, 0, DIM, "", true)
if originRing then
    originRing.draw.Filled = false
    originRing.draw.Thickness = 1
end

local guide = { round = roundSerial }
local function clearGuide()
    guide.anchor, guide.distance, guide.px, guide.py = nil, nil, nil, nil
    guide.round = roundSerial
end

local sampleErrors = {}
local function safeSample(sample, argument)
    local ok, err = pcall(sample, argument)
    if ok then
        sampleErrors[sample] = nil
    elseif sampleErrors[sample] ~= tostring(err) then
        sampleErrors[sample] = tostring(err)
        log(sampleErrors[sample])
    end
    return ok
end

local function samplePeek(held)
    if guide.round ~= roundSerial then clearGuide() end
    if not settings.peek or not held or not hasPosition then
        clearGuide()
        return
    end
    local player = entity.get_local_player()
    if not player or (entity.is_alive and not entity.is_alive(player)) then
        clearGuide()
        return
    end
    local position = entity.get_player_position(player)
    if not position then
        clearGuide()
        return
    end
    if not guide.anchor then guide.anchor = position end
    local anchor = guide.anchor
    local dx, dy, dz = position.X - anchor.X, position.Y - anchor.Y, position.Z - anchor.Z
    guide.distance = math.sqrt(dx * dx + dy * dy + dz * dz)
    guide.px, guide.py = nil, nil
    if settings.peekMarker and render and render.world_to_screen then
        local px, py, visible = render.world_to_screen(anchor)
        if visible and type(px) == "number" and type(py) == "number" then
            guide.px, guide.py = px, py
        end
    end
end

-- One excursion per key press. Only the native Ragebot selects and fires.
local excursion = {}
local function releasePeekAim()
    requestAim("peek",false)
end
local function stopPeek(status)
    local s = excursion
    if s.moving then pcall(function() s.hum:Move(Vector3.new(0,0,0), false) end) end
    releasePeekAim()
    excursion = { status = status, done = status ~= nil }
end

local function flat(x,z)
    return Vector3.new(x,0,z)
end

local function pathClear(from, to, enemy)
    local fraction, hit = peekTrace(from, to)
    if fraction and fraction >= 0.999 then return true end
    if not enemy or not hit then return false end
    return hit == enemy or (type(hit) == "number" and entity.get_player_slot and entity.get_player_slot(enemy) == hit)
end

local function exposed(eye, enemy)
    for _, part in ipairs({"chest","head"}) do
        local point = entity.get_player_hitbox_position(enemy, part)
        if point and pathClear(eye, point, enemy) then return true end
    end
    return false
end

local function scanPeek(s, eye, pos)
    local camera = workspace and workspace.CurrentCamera
    local right = camera and camera.CFrame.RightVector
    if not right then return end
    local axis = flat(right.X,right.Z)
    if axis.Magnitude < 0.01 then return end
    axis = axis.Unit
    local enemies = entity.get_enemies and entity.get_enemies() or entity.get_players(true)
    if not enemies or #enemies == 0 then return end
    local candidates = {}
    for i=1,math.min(4,#enemies) do
        local enemy = enemies[(s.offset+i-1)%#enemies+1]
        if enemy ~= s.player and entity.is_alive(enemy)
            and not (plist and plist.get and plist.get(enemy,"Whitelist") == true) then
            if exposed(eye,enemy) then return pos,enemy,0 end
            candidates[#candidates+1] = enemy
        end
    end
    s.offset = (s.offset + 4) % #enemies
    if #candidates == 0 then return end
    local blocked = {}
    for step=1,math.ceil(settings.peekRange/2) do
        local dist = math.min(step*2,settings.peekRange)
        for side=-1,1,2 do
            if not blocked[side] then
                local delta = axis * (side*dist)
                local margin = axis * (side*(dist+0.65))
                local dest = pos+delta
                if not pathClear(eye,eye+margin) or not pathClear(pos,pos+margin)
                    or pathClear(dest,dest+Vector3.new(0,-5,0)) then
                    blocked[side] = true
                else
                    for _,enemy in ipairs(candidates) do
                        if exposed(eye+delta,enemy) then return dest,enemy,side end
                    end
                end
            end
        end
        if blocked[-1] and blocked[1] then break end
    end
end

local function returnPeek(s,now)
    s.status,s.goal,s.deadline = "RETURN",s.origin,now+1.6
    releasePeekAim()
end
if not dreamReady then
onPeekShot = function()
    local s = excursion
    if s.goal and s.status ~= "RETURN" then returnPeek(s,os.clock()) end
end

end
local function drivePeek(held,now)
    local s = excursion
    if not held or not settings.aiPeek then
        if s.status then stopPeek() end
        return
    end
    if s.done then return end
    local player = entity.get_local_player()
    if not player or not entity.is_alive(player) or (s.round and s.round ~= roundSerial) then
        stopPeek("CANCELLED")
        return
    end
    local pos = entity.get_player_position(player)
    if not pos then stopPeek("CANCELLED") return end
    if not s.status then
        local character = game:GetService("Players").LocalPlayer.Character
        s.hum = character and character:FindFirstChildOfClass("Humanoid")
        if not s.hum then stopPeek("NATIVE ONLY") return end
        s.status,s.origin,s.player,s.round = "SCAN",pos,player,roundSerial
        s.nextScan,s.offset = 0,0
    end
    if (pos-s.origin).Magnitude > settings.peekRange+2 then stopPeek("CANCELLED") return end
    if s.status == "SCAN" then
        if now < s.nextScan then return end
        s.nextScan = now+0.12
        if movement and movement.is_grounded and not movement.is_grounded(player) then return end
        local eye = client.eye_position and client.eye_position() or entity.get_player_hitbox_position(player,"head")
        if not eye then return end
        local goal, enemy, side = scanPeek(s,eye,pos)
        if not goal then return end
        s.goal,s.enemy,s.deadline = goal,enemy,now+1.25
        s.status = side == -1 and "< LEFT" or side == 1 and "RIGHT >" or "READY"
    end
    local delta = flat(s.goal.X-pos.X,s.goal.Z-pos.Z)
    if s.status == "RETURN" then
        if delta.Magnitude <= 0.38 then stopPeek("HOME") return end
        if now >= s.deadline then stopPeek("BLOCKED") return end
    elseif now >= s.deadline or not entity.is_alive(s.enemy) then
        returnPeek(s,now)
        delta = flat(s.goal.X-pos.X,s.goal.Z-pos.Z)
    elseif s.status == "READY" or delta.Magnitude <= 0.32 then
        if s.status ~= "HOLD" then
            s.status,s.deadline = "HOLD",now+settings.peekWait/1000
            requestAim("peek",true)
        end
        delta = flat(0,0)
    end
    s.moving = true
    s.hum:Move(delta.Magnitude > 0.01 and delta.Unit * math.min(1,delta.Magnitude*1.6) or flat(0,0),false)
end

local function samplePeekBind()
    local held = solver.peekHeld()
    held = held and not (input and input.is_typing and input.is_typing()) and not (ui and ui.is_menu_open and ui.is_menu_open())
    updateNativePeek(held)
    if settings.aiPeek or excursion.status then drivePeek(held,os.clock()) end
    if hasDrawing then samplePeek(held) end
end
local nextCombat, nextPeek, nextClock, nextSweep, nextViewport = 0, 0, 0, 0, 0
local lastFrame = os.clock()
local width, height = 0, 0
local fps, antiAimSide, online = 60, 0, false

local function sampleCombat(now)
    antiAimSide = 0
    if settings.antiAim and settings.crosshair and aa.get_info then
        local info = aa.get_info()
        antiAimSide = info and (info.desync_side or info[3]) or 0
    end
    if not settings.resolver then return end
    syncRage(now, true)
    local key=solver.lastKey
    adaptResolver(key, now)
    if now < nextSweep then return end
    nextSweep = now + 0.25
    for slot, record in pairs(records) do
        if next(record.overrides) ~= nil or (slot == key and next(record.angleMisses)) then
            syncTargetOverrides(record, now)
        end
    end
    for id, shot in pairs(shots) do
        if now - shot.time > SHOT_LIFETIME or records[shot.key] ~= shot.record then shots[id] = nil end
    end
end

local function readEpoch()
    if os.time then return os.time() end
    if DateTime and DateTime.now then return DateTime.now().UnixTimestamp end
end

local function sampleClock()
    if not settings.hud or not hasDrawing then return end
    local ok, epoch = pcall(readEpoch)
    if ok and type(epoch) == "number" then
        local msk = math.floor((epoch + 10800) % 86400)
        setText(watermark[4], string.format("%02d:%02d:%02d", math.floor(msk / 3600), math.floor(msk / 60) % 60, msk % 60))
    end
    local pingOk, ping = false, nil
    if client.latency then pingOk, ping = pcall(client.latency) end
    online = pingOk and type(ping) == "number" and ping >= 0
    local text = settings.hudDetail and string.format("%.0f FPS", fps) or ""
    if settings.hudDetail and online then text = text .. string.format("  /  %.0f ms", ping * 1000) end
    setText(watermark[7], text)
end

local function readViewport()
    if render and render.screen_size then
        local w, h = render.screen_size()
        if type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then
            width, height = w, h
            return
        end
    end
    local camera = workspace and workspace.CurrentCamera
    if camera and camera.ViewportSize then
        width, height = camera.ViewportSize.X, camera.ViewportSize.Y
    end
end

-- Shared HUD pool. Space is reserved only for visible rows.
function solver.installHUD()
    local ink,edge,violet=rgb(12,9,20),rgb(86,70,113),rgb(195,159,255)
    local pearl,rose,muted=rgb(244,239,255),rgb(255,154,182),rgb(175,166,193)
    local function part(group,kind,x,y,w,h,c,a,z,str,center)
        local p=overlay(kind,x,y,w,h,c,str,center)
        p.opacity=a
        p.draw.ZIndex=z
        group[#group+1]=p
        return p
    end
    local function box(g,x,y,w,h,c,a,z)
        return part(g,"Square",x,y,w,h,c,a or 1,z or 98)
    end
    local function label(g,x,y,size,c,str,center)
        local p=part(g,"Text",x,y,size,0,c,1,100,str,center)
        p.draw.Outline=true
        return p
    end
    local function resize(p,w,h)
        if p.w~=w or p.h~=h then p.w,p.h,p.scale=w,h,nil end
    end
    local function show(g,on,x,y,s,a)
        if not on and not g.live then return end
        g.live=on
        for _,p in ipairs(g) do
            if on and p.kind=="Line" then
                if p.x0~=x or p.y0~=y or p.zoom~=s then
                    p.draw.From=positionVector(x+p.x*s,y+p.y*s)
                    p.draw.To=positionVector(x+(p.x+p.w)*s,y+(p.y+p.h)*s)
                    p.draw.Thickness=math.max(1,s*(p.opacity<.3 and 3 or 1))
                    p.x0,p.y0,p.zoom=x,y,s
                end
            elseif on then positionOverlay(p,x,y,s) end
            setOverlay(p,on,p.opacity*(a or 1))
        end
    end
    local head,keys,rows,slots={},{},{},{}
    -- A silver tracery cross with a faceted amethyst centre.
    local halo={}
    for i=1,5 do
        local disc=part(halo,"Circle",27,24,23-i*3,0,violet,.024+i*.014,98)
        disc.draw.Filled=true
        disc.draw.NumSides=32
    end
    local function stroke(x1,y1,x2,y2,c,a)
        part(head,"Line",27+x1,24+y1,x2-x1,y2-y1,c,a or 1,99)
    end
    for _,sign in ipairs({-1,1}) do
        local function arc(x1,y1,x2,y2,c,a)
            stroke(sign*x1,y1,sign*x2,y2,c,a)
        end
        arc(0,-18,3,-12,pearl)
        arc(3,-12,1.5,-9,violet)
        arc(1.5,-9,1.5,-4,pearl)
        arc(1.5,4,1.5,14,pearl)
        arc(1.5,14,3,17,violet)
        arc(3,17,0,26,pearl)
        arc(0,4,4,0,violet)
        arc(4,0,0,-4,pearl)
        for _,k in ipairs({-1,1}) do
            arc(4,k*1.5,9,k*1.5,pearl)
            arc(9,k*1.5,12,k*3,violet)
            arc(12,k*3,18,0,pearl)
            arc(3,k*8,8,k*3,violet,.56)
        end
    end
    stroke(0,-15,0,-5,violet,.65)
    stroke(0,5,0,22,violet,.65)
    box(head,25.5,22.5,3,3,WHITE,1,100)
    -- Prepacked Old English wordmark. Only reposition it on layout changes.
    local gothic,plain={},{}
    label(plain,52,7,18,pearl,WATERMARK_TITLE)
    local function lettering(data,c,z,a)
        for i=1,#data,8 do
            local function byte(j) return tonumber(data:sub(i+j,i+j+1),16) end
            box(gothic,51+byte(0),4+byte(2),byte(4),byte(6),c,a,z).sharp=true
        end
    end
    lettering("200008032d0003134f0003131d0102131f01010730010112520101121c02011231020112530201121b0301112103070132030206540302060504021307040305120404051a0401042204051028040311340401103d04040946040509560401100305020e0a0503120d0502051005020e1605020e1905010320050203270501042b05010f3505030d380501033b05020e41050107440502044b05030e5705030d5a0501030206010d0f06010d1806010c3a06010d420601052c07010b430701030809020f1209010b1409020b3309010b4509010b5509010b0e0a010c440a010a430b01083d0d01073e0d0101460d0107490d0206070e0109470e0205130f01051a0f01041f0f0304320f0105390f01043e0f0504540f01054e1001030d110106271101063512020157120201041301051f1301013e130301471301014a130301031401042414030402150103231501032815020128160101051701010a170201",ink,99,.78)
    lettering("2101020125010111260101022e010104500101041e020103220203012f020103510201031d030110230302103003010f5203010f1c04010f310402035304020306050302130502021b0501022905010f330501033e05020347050302550501030406020c0906020c0c0602031106010c120601011506020c1a0601011e060301270602022a06010d3406020c370601013c06010c3d06010140060105450602014a06030c5606020c590601010307010b070702010b07010d0f07020a140701011707010a260701012e07020b320701013607010a3b07010b4107010345070101480702015007020b540701015807010a2b0801093f08010142080101460801033f0a0102470a03013d0b0201450b0108480b02013d0c0101440c0106080f0101460f0104490f0102121002021b1001021e1001032010010122100102311002023a1001023d100202411002014710020153100202061101020f110101141101021f110101331101023f110301471101014d11010155110102051201010a1201010c1201041312010128120103321201013e1202014b120101541201010d1301020514060227140102041501020b15010125150201031601010916020124160201",pearl,100,1)
    watermark[4]=label(head,153,11,12,pearl,"--:--:--")
    label(head,211,12,10,violet,"MSK")
    box(head,53,31,179,1,edge,.55)
    local pulse=box(head,50,35,11,11,violet,.18)
    box(head,53,38,5,5,violet)
    watermark[7]=label(head,65,34,11,muted,"")
    label(keys,13,8,12,pearl,"KEYBINDS")
    box(keys,91,14,108,1,edge,.72)
    local count=label(keys,221,8,12,violet,"00",true)
    local function row()
        local g={fx={}}
        rows[#rows+1]=g
        box(g,13,11,4,4,violet)
        g.name=label(g,25,6,12,pearl,"")
        g.key=label(g,191,6,11,WHITE,"",true)
        local f=g.fx
        box(f,9,7,12,12,violet,.12,98)
        box(f,11,9,8,8,violet,.2,98)
        return g
    end

    local function keyName(k)
        if k==nil or type(k)=="boolean" or type(k)=="table" then return end
        local v=tostring(k):match("([^%.]+)$") or ""
        v=v:upper():gsub("LEFT","L"):gsub("RIGHT","R"):gsub("CONTROL","CTRL"):gsub("MOUSEBUTTON","M")
        if v~="" and v~="UNKNOWN" and v~="NONE" and v~="UNBOUND" then return v:sub(1,8) end
    end
    local function describe(t)
        if type(t)~="table" then return nil end
        return keyName(t.key or t.Key or t.keyCode or t.KeyCode or t.keycode or t.boundKey)
    end
    local standard={
        {name="Tank AA",key=TANK_KEY},{name="Resolver",key=RESOLVER_KEY},
        {name="AI Peek",key="HOLD"},{name="Double tap",key="DT"},
        {name="Jump Scout",key="AUTO"}
    }
    local extra,display={},{}
    local sharedDock=false
    local job
    local function discover(chunk)
        local pause=chunk and solver.slice()
        local list=optionalRead(ui and ui.list)
        if type(list)~="table" then return end
        local dock=false
        local found,seen,byFlag,byPath,checked={},{},{},{},{}
        local function inspect(path,flag,raw)
            if pause then pause() end
            if type(path)~="string" then return end
            local plain=path:gsub("%s*%[[^%]]+%]%s*$","")
            flag=flag or path:match("%[([^%]]+)%]%s*$")
            raw=raw or byFlag[flag] or byPath[plain]
            local name=plain:match("([^>/]+)$") or plain
            name=name:match("^%s*(.-)%s*$")
            local id=compactName(name)
            if name=="" or raw==peekBind or id=="peekbind" or id=="peekbindleftalt" then return end
            local t=type(raw)=="table" and raw or {}
            local kind=compactName(t.type or t.Type or t.kind or t.Kind or t.class)
            local bind=t.keybind or t.Keybind or t.KeyBind or t.bind or t.Bind or t.hotkey
            local tag=compactName(flag)
            local special=id=="doubletap" or id=="peekassist"
            local function marked(v)
                return v=="key" or v:find("keybind",1,true) or v:find("hotkey",1,true) or v:match("bind$") or v:match("bindkey$")
            end
            if plain:lower():find("bettergoth",1,true) then dock=true end
            local lookup=flag or plain
            if checked[lookup] or checked[plain] or (raw and checked[raw]) then return end
            checked[lookup],checked[plain]=true,true
            if raw then checked[raw]=true end
            if not special and not bind and not describe(t) and not marked(id) and not marked(tag)
                and (kind=="slider" or kind=="combobox" or kind=="label" or kind=="colorpicker"
                    or kind=="button" or kind=="textbox") then return end
            local ref,second
            if type(ui.reference)=="function" then
                local ok,a,b=pcall(ui.reference,flag or plain)
                if (not ok or not a) and flag then ok,a,b=pcall(ui.reference,plain) end
                if ok then ref,second=a,b end
            end
            ref=ref or raw
            if not bind and type(second)=="table" then
                local typ=compactName(second.type or second.Type or second.kind)
                if describe(second) or marked(typ) or second.is_active or type(optionalRead(second.get,second))=="boolean" then
                    bind=second
                end
            end
            if ref==peekBind then return end
            local key=describe(bind) or keyName(bind) or describe(t) or describe(ref)
            if type(ref)=="table" and kind=="" then kind=compactName(ref.type or ref.Type or ref.kind) end
            if not (key or marked(kind) or marked(id) or marked(tag) or special or type(bind)=="table") then return end
            local identity=tostring(flag or plain):lower()
            if seen[identity] or seen[plain] or (raw and seen[raw]) or (ref and seen[ref]) then return end
            if ref then seen[ref]=true end
            seen[identity],seen[plain]=true,true
            if raw then seen[raw]=true end
            if type(bind)=="table" then seen[bind]=true end
            local mode=t.mode or t.Mode or (type(bind)=="table" and (bind.mode or bind.Mode))
            local entry={name=name,ref=ref,raw=t,bind=bind,key=key,mode=mode,identity=identity}
            if id=="doubletap" or id=="doubletapbind" or id=="doubletapkeybind" then
                if not found.dt or key then found.dt=entry end
            else
                found[#found+1]=entry
            end
        end
        for flag,t in pairs(list.flags or {}) do if pause then pause() end byFlag[flag]=t end
        for path,t in pairs(list.paths or {}) do if pause then pause() end byPath[path]=t end
        for _,t in ipairs(list.elements or {}) do
            if pause and #list.elements>40 then pause() end
            if type(t)=="table" then
                local flag=t.flag or t.Flag
                if flag then byFlag[flag]=t end
                local path=t.path or t.Path
                if path then byPath[path]=t end
            end
        end
        for _,path in ipairs(list) do inspect(path) end
        for path,t in pairs(byPath) do inspect(path,nil,t) end
        for flag,t in pairs(byFlag) do
            local r=type(t)=="table" and t or {}
            inspect(r.path or r.Path or r.name or r.Name or flag,flag,t)
        end
        for _,t in ipairs(list.elements or {}) do
            if type(t)=="table" then inspect(t.path or t.Path or t.name or t.Name,t.flag or t.Flag,t) end
        end
        table.sort(found,function(a,b) return a.identity<b.identity end)
        extra,sharedDock=found,dock
    end
    local function readBind(b)
        local ref=b.ref
        local bind=type(b.bind)=="table" and b.bind or b.raw
        b.key=describe(bind) or describe(ref) or b.key
        local active=optionalRead(bind.is_active,bind)
        if active==nil and ref then active=optionalRead(ref.is_active,ref) end
        if active==nil then active=bind.active end
        if active==nil then active=bind.Active end
        local val=optionalRead(bind.get,bind)
        if val==nil and type(b.bind)=="table" then
            val=bind.value
            if val==nil then val=bind.Value end
        end
        if val==nil and ref then val=optionalRead(ref.get,ref) end
        if val==nil and ref then val=optionalRead(ui.get,ref) end
        if val==nil then val=bind.value end
        if val==nil then val=bind.Value end
        if type(val)=="table" then
            b.key=describe(val) or b.key
            val=val.active
        end
        if active==nil then active=val end
        return active==true or active==1
    end
    local function sampleBinds(now)
        local enabled=dreamReady and solver.peekControl and optionalRead(solver.peekControl.get,solver.peekControl)
        standard[1].on,standard[2].on=settings.antiAim,settings.resolver
        standard[3].on=(enabled or (not dreamReady and settings.peek)) and
            solver.peekHeld()
        standard[3].key=describe(peekBind) or "HOLD"
        local dt=optionalRead(rage and (rage.is_dt_active or rage.is_double_tap_active))
        if dt==nil and extra.dt then dt=optionalRead(readBind,extra.dt) end
        standard[4].on=dt==true
        standard[4].key=extra.dt and extra.dt.key or "DT"
        standard[5].on=aimUsers.jump
        for _,b in ipairs(extra) do b.on=optionalRead(readBind,b)==true end
    end

    for i=1,3 do
        local g={}
        slots[i]=g
        g.aura=box(g,7,12,22,23,violet,.11)
        g.beam=box(g,4,19,28,4,violet,.21)
        g.bar=box(g,6,47,234,1,violet)
        g.stem=box(g,17,13,2,22,violet)
        g.arm=box(g,11,20,14,2,violet)
        g.title=label(g,34,7,12,violet,"")
        g.name=label(g,84,7,12,pearl,"")
        g.detail=label(g,34,26,11,muted,"")
    end
    local queue,serial={},roundSerial
    local function checkRound()
        if serial~=roundSerial then queue,serial={},roundSerial end
    end
    local function clean(v,fallback,n)
        local t=tostring(v or ""):gsub("[^%w_ %-]","")
        return t~="" and t:sub(1,n) or fallback
    end
    function solver.notifyShot(e,hit)
        if not e or (hit and not settings.hitHud) or (not hit and not settings.missHud) then return end
        checkRound()
        local now=os.clock()
        for _,v in ipairs(queue) do
            if e.id~=nil and v.id==e.id and now-v.time<1 then return end
        end
        local target=e.target
        local name=target and optionalRead(entity and entity.get_player_name,target)
        local who=clean(name,target and ("#"..tostring(target)) or "Unknown",15)
        local zone=clean(e.hitbox,"",12):upper()
        local lethal=hit and tonumber(e.health_remaining)==0
        local detail
        if hit then
            local damage=tonumber(e.damage)
            detail=damage and string.format("%.0f DMG",damage) or "HIT"
            if tonumber(e.health_remaining) then
                detail=detail..string.format("  /  %.0f HP",tonumber(e.health_remaining))
            end
        else
            detail=clean(e.reason,"Unknown",16):upper()
        end
        if zone~="" then detail=zone.."  /  "..detail end
        table.insert(queue,1,{id=e.id,time=now,name=who,hit=hit,detail=detail,
            title=lethal and "KILL" or hit and "HIT" or "MISS"})
        queue[4]=nil
    end
    local nextRead,nextScan,wasOpen,n=0,0,false,0
    local function collect(list)
        for _,b in ipairs(list) do
            if b.on==true then
                n=n+1
                display[n]=b
            end
        end
    end
    local nextIdle=0
    function solver.hudFrame(now,menuOpen)
        if job then
            local ok=coroutine.resume(job,true)
            if not ok or coroutine.status(job)=="dead" then
                job=nil
                nextRead,nextIdle,nextScan=now,now,now+4
            end
        end
        if now<nextIdle and #queue==0 and menuOpen==wasOpen then return end
        nextIdle=now+.04
        checkRound()
        if not job and (settings.keysHud or settings.hudSide==1) and (now>=nextScan or (menuOpen and not wasOpen)) then
            nextScan=now+4
            if solver.canSlice then
                job=coroutine.create(discover)
                local ok=coroutine.resume(job,true)
                if not ok or coroutine.status(job)=="dead" then job=nil end
            else pcall(discover) end
            nextRead=now
        end
        wasOpen=menuOpen
        if settings.keysHud and now>=nextRead then
            nextRead=now+.065
            sampleBinds(now)
        end
        n=0
        if settings.keysHud then
            collect(standard)
            collect(extra)
        end
        local base=math.min(settings.hudScale/100,(width-24)/246,height/430)
        if base<=0 then return end
        local reserved=(settings.hud and 65 or 0)+41+165
        local capacity=math.max(1,math.floor(((height-24)/base-reserved)/27))
        local cols=math.max(1,math.min(math.ceil(n/capacity),math.floor((width-24)/(246*base))))
        local per=math.max(1,math.ceil(n/cols))
        local s=math.min(base,(height-24)/(reserved+per*27))
        if s<=0 then return end
        local alignLeft=settings.hudSide==3 or (settings.hudSide==1 and sharedDock)
        local y,x=12,alignLeft and 12 or width-12-246*s
        local glow=.69+.3*math.sin(math.floor(now*16)*.152)
        if halo.live~=settings.hud or halo.x~=x or halo.y~=y or halo.s~=s then
            halo.x,halo.y,halo.s=x,y,s
            show(halo,settings.hud,x,y,s,.73)
        end
        if settings.hud then
            pulse.opacity=online and (.18+.1*math.sin(now*3.8)) or .04
            if not settings.hudDetail then setText(watermark[7],"P E N A B L O X") end
        end
        if head.style~=settings.gothicTitle or head.live~=settings.hud or head.x~=x or head.y~=y or head.s~=s then
            head.x,head.y,head.s,head.style=x,y,s,settings.gothicTitle
            show(gothic,settings.hud and settings.gothicTitle,x,y,s)
            show(plain,settings.hud and not settings.gothicTitle,x,y,s)
            show(head,settings.hud,x,y,s)
        elseif settings.hud then
            setOverlay(pulse,true,pulse.opacity)
        end
        if settings.hud then y=y+65*s end
        local left=alignLeft and 12 or width-12-246*cols*s
        for i=1,math.max(#rows,n) do
            local g=rows[i] or row()
            if i<=n then
                local b=display[i]
                local bx=left+math.floor((i-1)/per)*246*s
                local by=y+(29+((i-1)%per)*27)*s
                if g.entry~=b then
                    g.entry=b
                    setText(g.name,#b.name>18 and b.name:sub(1,16)..".." or b.name)
                end
                setText(g.key,b.key or (b.mode=="Hold" and "HOLD") or (b.on and "ON" or "OFF"))
                if not g.live or g.x~=bx or g.y~=by or g.s~=s then
                    g.x,g.y,g.s=bx,by,s
                    show(g,true,bx,by,s)
                end
                show(g.fx,true,bx,by,s,glow)
            else
                show(g,false)
                show(g.fx,false)
            end
        end
        if n>0 then
            if keys.num~=n then
                keys.num=n
                setText(count,string.format("%02d",n))
            end
        end
        show(keys,n>0,left,y,s)
        if n>0 then y=y+(41+per*27)*s end
        for i=#queue,1,-1 do
            local v=queue[i]
            if now-v.time>=settings.toastTime or (v.hit and not settings.hitHud) or (not v.hit and not settings.missHud) then
                table.remove(queue,i)
            end
        end
        for i,g in ipairs(slots) do
            local v=queue[i]
            if v then
                if g.data~=v then
                    g.data=v
                    local c=v.hit and violet or rose
                    g.aura.draw.Color,g.beam.draw.Color=c,c
                    g.title.draw.Color,g.bar.draw.Color,g.stem.draw.Color,g.arm.draw.Color=c,c,c,c
                    setText(g.title,v.title)
                    setText(g.name,v.name)
                    setText(g.detail,v.detail)
                end
                local age=now-v.time
                local fade=math.clamp(math.min(age/.14,(settings.toastTime-age)/.26),0,1)
                fade=fade*fade*(3-2*fade)
                resize(g.bar,math.max(1,math.floor(234*(1-age/settings.toastTime))),1)
                local dest=y+(i-1)*55*s
                v.y=dest+((v.y or dest)-dest)*math.exp(-20*(now-(v.last or now)))
                v.last=now
                show(g,true,x+(alignLeft and -16 or 16)*(1-fade),math.floor(v.y+.5),s,fade)
            else
                g.data=nil
                show(g,false)
            end
        end
    end
end
if hasDrawing then solver.installHUD() end


-- Local smooth-plastic accessories. Geometry is built once, then only its pivots move.
function solver.installAccessories()
    local api=render or renderer or {}
    local pi,sin,cos=math.pi,math.sin,math.cos
    local v3=Vector3 and Vector3.new
    local cf=CFrame and CFrame.new
    local rot=CFrame and CFrame.Angles
    local native=Instance and Instance.new and v3 and cf and rot and CFrame.fromMatrix
        and Color3 and Color3.fromRGB and Enum and Enum.Material and Enum.MeshType
    local direct=not hasDrawing
    local nextFrame,players,lastStatus=0,nil,nil
    local function status(text)
        if text~=lastStatus then
            lastStatus=text
            if text then log("Accessories: "..text) end
        end
    end
    local palette,screenColors={},{}
    local function rainbow(i)
        local function channel(phase)
            return math.floor(64+191*math.clamp(math.abs((i/32+phase)%6-3)-1,0,1))
        end
        return channel(0),channel(4),channel(2)
    end
    local function tint(r,g,b)
        return Color3.fromRGB(r,g,b)
    end
    -- Span, height and thickness are measured in the shoulder's local space.
    -- Each strip has a start, a tip, width, depth and front-to-back layer.
    local flights={
        {.58,.65, 3.14,2.77,.47,.23,.015},
        {.65,.53, 3.40,2.15,.52,.24,.055},
        {.68,.40, 3.40,1.56,.54,.24,.10},
        {.65,.28, 3.24,.94,.55,.25,.14},
        {.61,.20, 2.98,.32,.56,.25,.18},
        {.53,.12, 2.61,-.27,.55,.25,.22},
        {.39,.03, 2.17,-.76,.51,.24,.25},
        {.28,-.04,1.65,-1.13,.46,.23,.27},
        {.17,-.09,1.11,-1.30,.38,.21,.28},
    }
    local coverts={
        {.18,.52,2.15,1.82,.47,.27,.25},
        {.14,.42,2.21,1.25,.51,.28,.30},
        {.09,.30,2.08,.67,.53,.27,.35},
        {.04,.19,1.85,.14,.53,.28,.39},
        {.02,.09,1.48,-.31,.49,.28,.42},
        {.02,.02,1.02,-.64,.42,.25,.44},
    }
    local models,view={},{}
    local function discardNative()
        for _,g in pairs(models) do pcall(function() g.model:Destroy() end) end
        models={}
        if view.gui then pcall(function() view.gui:Destroy() end) end
        view={}
    end
    local function park(g)
        if g and g.parent then
            g.model.Parent=nil
            g.parent,g.last=nil,nil
        end
    end
    local function parkAll()
        for _,g in pairs(models) do park(g) end
        if view.gui and view.open then view.gui.Enabled=false view.open=false end
    end
    local function group(name)
        local g={model=Instance.new("Model"),scale=1}
        models[name]=g
        g.model.Name="Gothic "..name
        g.model.WorldPivot=cf()
        return g
    end
    local function place(g,parent,pose,scale)
        if g.scale~=scale then
            g.model:ScaleTo(scale)
            g.scale=scale
            g.last=nil
        end
        if g.last~=pose then
            g.model:PivotTo(pose)
            g.last=pose
        end
        if g.parent~=parent then
            g.model.Parent=parent
            g.parent=parent
        end
    end
    local function part(g,kind,size,pose,color,material)
        local obj=Instance.new(kind)
        obj.Parent=g.model
        obj.Anchored=true
        obj.CanCollide=false
        obj.CanTouch=false
        obj.CanQuery=false
        obj.CastShadow=false
        obj.Material=material or Enum.Material.SmoothPlastic
        obj.Color=color
        obj.Reflectance=material and 0 or .055
        obj.Size=size
        obj.CFrame=pose
        return obj
    end
    local function oval(g,pose,length,width,depth,color)
        local obj=part(g,"Part",v3(length,width,depth),pose,color)
        local mesh=Instance.new("SpecialMesh")
        mesh.Parent=obj
        mesh.MeshType=Enum.MeshType.Sphere
        mesh.Scale=v3(1,1,1)
    end
    local function crown()
        local g=group("Crown")
        local purple=tint(132,54,231)
        local half=pi/24
        local r,h=1.54,.81
        local reach=r*cos(half)
        local len=math.sqrt(reach*reach+h*h)
        -- Two solid half-panels share a slope. Their outside faces meet at the apex.
        for i=0,23 do
            local angle=i*2*half
            local radial=v3(cos(angle),0,sin(angle))
            local tangent=v3(-sin(angle),0,cos(angle))
            local up=v3(-reach*cos(angle)/len,h/len,-reach*sin(angle)/len)
            local normal=v3(h*cos(angle)/len,reach/len,h*sin(angle)/len)
            local middle=radial*reach
            local span=r*sin(half)+.001
            for sign=-1,1,2 do
                local back=tangent*(-sign)
                local right=up:Cross(back)
                local center=middle+up*(len/2)-back*(span/2)-normal*.022
                part(g,"WedgePart",v3(.044,len,span),CFrame.fromMatrix(center,right,up,back),purple)
            end
        end
        local disc=part(g,"Part",v3(.085,3.11,3.11),cf(0,-.031,0)*rot(0,0,pi/2),tint(88,31,168))
        disc.Shape=Enum.PartType.Cylinder
        disc.Size=v3(.085,3.11,3.11)
        oval(g,cf(0,.782,0),.24,.145,.24,tint(194,124,255))
        return g
    end
    local function bezel()
        local g=group("Rim")
        g.segments={}
        local radius=1.555
        for i=0,23 do
            local angle=2*pi*i/24
            local pose=rot(0,-angle,0)*cf(radius*cos(pi/24),-.029,0)
            local obj=part(g,"Part",v3(.055,.058,2*radius*sin(pi/24)+.008),pose,tint(rainbow(i*8)),Enum.Material.Neon)
            g.segments[i+1]=obj
        end
        g.rgb=true
        return g
    end
    local function wing(name,side)
        local g=group(name)
        local function feather(f,color)
            local dx,dy=f[3]-f[1],f[4]-f[2]
            local length=math.sqrt(dx*dx+dy*dy)
            local x,y=(f[1]+f[3])*.5,(f[2]+f[4])*.5
            local pose=cf(side*x,y,f[7])*rot(0,0,side*math.atan2(dy,dx))
            oval(g,pose,length,f[5],f[6],color)
        end
        local white=tint(255,255,255)
        local bone=tint(244,246,255)
        local shade=tint(221,227,249)
        -- A single overlapping palm keeps the center opaque even when viewed edge-on.
        feather({-.13,-.11,2.38,1.41,1.40,.43,.115},shade)
        for i,f in ipairs(flights) do feather(f,i%2==1 and bone or tint(232,237,254)) end
        for i,f in ipairs(coverts) do feather(f,i%2==1 and white or bone) end
        feather({-.16,-.19,1.34,1.30,.70,.41,.42},white)
        feather({-.15,-.12,.80,.52,.55,.31,.58},bone)
        return g
    end
    local function previewHost(layout)
        if not view.gui then
            local user=game:GetService("Players").LocalPlayer
            local parent=user and user:FindFirstChildOfClass("PlayerGui")
            if not parent then return end
            local gui=Instance.new("ScreenGui")
            view.gui=gui
            gui.Name="GothicAccessories"
            gui.Enabled=false
            gui.IgnoreGuiInset=true
            gui.ResetOnSpawn=false
            gui.DisplayOrder=100001
            local panel=Instance.new("ViewportFrame")
            panel.Parent=gui
            panel.Active=false
            panel.BackgroundTransparency=1
            panel.BorderSizePixel=0
            panel.AnchorPoint=Vector2.new(.5,.5)
            panel.Ambient=tint(166,165,190)
            panel.LightColor=tint(246,239,255)
            panel.LightDirection=v3(.55,-.84,-.63)
            local lens=Instance.new("Camera")
            lens.Parent=panel
            lens.FieldOfView=26
            lens.CFrame=CFrame.lookAt(v3(0,3.65,14.4),v3(0,.97,0))
            panel.CurrentCamera=lens
            view.panel=panel
            gui.Parent=parent
        end
        if view.s~=layout.s then
            view.panel.Size=UDim2.new(0,layout.s*12,0,layout.s*6.8)
            view.s=layout.s
        end
        if view.x~=layout.x or view.y~=layout.y then
            view.panel.Position=UDim2.new(0,layout.x,0,layout.y-layout.s)
            view.x,view.y=layout.x,layout.y
        end
        if not view.open then view.gui.Enabled=true view.open=true end
        return view.panel
    end
    local function backAxes(root)
        local frame=root.CFrame
        local r=frame and frame.RightVector
        local u=frame and frame.UpVector
        local x,y,z=r and r.X or 1,r and r.Y or 0,r and r.Z or 0
        local a,b,c=u and u.X or 0,u and u.Y or 1,u and u.Z or 0
        return x,y,z,a,b,c,y*c-z*b,z*a-x*c,x*b-y*a
    end
    local function solid(host,head,root,lift,now,animate)
        if settings.chinaHat then
            local scale=settings.hatSize*.01
            local frame=cf(head.X,head.Y+lift+.055,head.Z)
            local hat=models.Crown or crown()
            local rim=models.Rim or bezel()
            if rim.rgb~=settings.rainbowRim then
                local lavender=tint(210,160,255)
                for i,seg in ipairs(rim.segments) do
                    seg.Color=settings.rainbowRim and tint(rainbow((i-1)*8)) or lavender
                end
                rim.rgb=settings.rainbowRim
            end
            place(hat,host,frame,scale)
            local spin=rim.rgb and animate and -now*.85 or 0
            place(rim,host,spin~=0 and frame*rot(0,spin,0) or frame,scale)
        else
            park(models.Crown) park(models.Rim)
        end
        if settings.wings then
            local p=root.Position
            local x,y,z,a,b,c,i,j,k=backAxes(root)
            local basis=CFrame.fromMatrix(v3(p.X+.31*a,p.Y+.31*b,p.Z+.31*c),
                v3(x,y,z),v3(a,b,c),v3(i,j,k))
            local beat=animate and sin(now*1.95) or 0
            local sweep=.31+.105*beat
            local size=settings.wingSpan*.01
            for side=-1,1,2 do
                local name=side<0 and "Left" or "Right"
                local g=models[name] or wing(name,side)
                local pose=basis*cf(.48*side,0,.49)*rot(0,-side*sweep,side*(.04*beat))
                place(g,host,pose,size)
            end
        else
            park(models.Left) park(models.Right)
        end
    end
    -- Fallback for builds which expose only screen drawing. No interior lines.
    local hat,wings={},{}
    local function hide(pool)
        if not pool.live then return end
        for _,item in ipairs(pool) do
            if item.on then item.draw.Visible=false item.on=false end
        end
        pool.live=false
    end
    local function clear(pool)
        for _,item in ipairs(pool) do
            if not item.direct then pcall(function() item.draw:Destroy() end) end
        end
    end
    local function primitive(pool,i,kind,z)
        if pool[i] then return pool[i] end
        local d=direct and {} or assert(Drawing.new(kind),"Drawing unavailable")
        local item={draw=d,direct=direct,z=z,kind=kind}
        pool[i]=item
        d.Visible=false
        d.ZIndex=z
        d.Transparency=1
        if kind=="Triangle" then d.Thickness=1 d.Filled=true else d.Thickness=2 end
        return item
    end
    local function paint(item,on,color)
        if on and item.color~=color then
            item.draw.Color=color
            item.color=color
        end
        if item.on~=on then item.draw.Visible=on item.on=on end
    end
    local function triangle(pool,i,a,b,c,color,z)
        local item=primitive(pool,i,"Triangle",z)
        if not a then paint(item,false) return end
        local d=item.draw
        d.PointA,d.PointB,d.PointC=a,b,c
        if not direct and not item.checked then
            if not d.Filled or not d.PointA then error("Filled triangles unavailable") end
            item.checked=true
        end
        paint(item,true,color)
    end
    local function flush(pool)
        if not pool.live then return end
        for _,item in ipairs(pool) do
            if item.on then
                local d=item.draw
                if item.kind=="Triangle" then
                    api.triangle(d.PointA,d.PointB,d.PointC,d.Color,true,1,d.ZIndex)
                elseif api.line then
                    local a,b=d.From,d.To
                    api.line(a.X or a.x,a.Y or a.y,b.X or b.x,b.Y or b.y,d.Color,2,d.ZIndex)
                end
            end
        end
    end
    local preview,cam,projectWorld
    local function screen(x,y,z)
        if preview then
            return preview.x+x*preview.s,preview.y+(-y+z*.21)*preview.s
        end
        local pos=v3(x,y,z)
        if cam and cam.WorldToViewportPoint then
            local pt=cam:WorldToViewportPoint(pos)
            if pt and pt.Z>.05 then return pt.X,pt.Y end
            return
        end
        local u,v,on=projectWorld(pos)
        if type(u)=="number" and type(v)=="number" and on~=false then return u,v end
        if u and type(u)~="number" and type(u)~="boolean" and v~=false then return u.X,u.Y end
    end
    local ring,edges={},{}
    local rimTone,under
    local function initFallback()
        if rimTone then return end
        rimTone,under=rgb(214,168,255),rgb(73,24,139)
        for i=0,191 do screenColors[i]=rgb(rainbow(i)) end
        for i=0,31 do
            local angle=i*pi/16
            local u,v=cos(angle+pi/32),sin(angle+pi/32)
            local glow=math.exp(-((u+.42)^2+(v-.9)^2)*10)
            local light=.5+.5*(-.62*u+.78*v)
            ring[i]={x=cos(angle),z=sin(angle),
                tint=rgb(math.floor(89+57*light+57*glow),math.floor(28+31*light+59*glow),math.floor(164+79*light+12*glow))}
        end
        palette={rgb(204,214,238),rgb(231,237,251),rgb(247,249,255),rgb(255,255,255)}
    end
    local function drawHat(p,lift,eye,now,animate)
        local size=settings.hatSize*.01
        local h,r=.81*size,1.56*size
        local x,y,z=p.X,p.Y+lift+.055,p.Z
        local dx,dy,dz=eye.X-x,eye.Y-y,eye.Z-z
        local dist=math.sqrt(dx*dx+dz*dz)
        if dist<.001 then dx,dz=0,1 else dx,dz=dx/dist,dz/dist end
        local ax,ay=screen(x,y+h,z)
        local lx,ly=screen(x-r*dz,y,z+r*dx)
        local rx,ry=screen(x+r*dz,y,z-r*dx)
        local fx,fy=screen(x+r*dx,y,z+r*dz)
        local bx,by=screen(x-r*dx,y,z-r*dz)
        if not (ax and lx and rx and fx and bx) then hide(hat) return end
        local below=dy<0
        local cx,cy=(fx+bx)*.5,(fy+by)*.5
        local ux,uy=(rx-lx)*.5,(ry-ly)*.5
        local vx,vy=(fx-bx)*.5,(fy-by)*.5
        local moved=not hat.live or hat.below~=below or math.abs(cx-hat.x)+math.abs(cy-hat.y)
            +math.abs(ux-hat.u)+math.abs(uy-hat.v)+math.abs(vx-hat.a)+math.abs(vy-hat.b)
            +math.abs(ax-hat.ax)+math.abs(ay-hat.ay)>.4
        local phase=settings.rainbowRim and (animate and math.floor(now*26)%192 or 0) or -1
        if not moved and phase==hat.phase then return end
        hat.live,hat.below,hat.phase=true,below,phase
        if moved then
            hat.x,hat.y,hat.u,hat.v,hat.a,hat.b=cx,cy,ux,uy,vx,vy
            hat.ax,hat.ay=ax,ay
            local tip=positionVector(ax,ay)
            local center=below and positionVector(cx,cy)
            for i=0,31 do
                local q=ring[i]
                edges[i]=positionVector(cx+q.x*ux+q.z*vx,cy+q.x*uy+q.z*vy)
            end
            for i=0,31 do
                local j=(i+1)%32
                local a,b=edges[i],edges[j]
                local front=dist*(ring[i].z+ring[j].z)*.5*h+(dy-h)*r*.99039>=0
                triangle(hat,i+1,front and tip,a,b,ring[i].tint,64)
                local seg=primitive(hat,33+i,"Line",65)
                seg.draw.From,seg.draw.To=a,b
                seg.draw.ZIndex=(front or below) and 65 or 62
            end
            if below or hat[65] then
                for i=0,31 do triangle(hat,65+i,center,edges[i],edges[(i+1)%32],under,63) end
            end
        end
        for i=0,31 do
            paint(hat[33+i],true,phase<0 and rimTone or screenColors[(i*6+phase)%192])
        end
    end
    -- Share the inner edge of adjacent feathers, including when projected at a slant.
    local function drawWings(root,now,animate)
        local p=root.Position
        local rx,ry,rz,ux,uy,uz,bx,by,bz=backAxes(root)
        local beat=animate and sin(now*1.95) or 0
        local size=settings.wingSpan*.01
        local sweep=.31+.105*beat
        local rise=beat*.04
        local function fan(list,origin,x,y,u,v,a,b,index,upper)
            local function point(j,k) return positionVector(x+j*u+k*a,y+j*v+k*b) end
            local previous=upper and point(1.05,1.38) or point(1.32,1.70)
            for i,f in ipairs(list) do
                local other=list[i+1]
                local tip=point(f[3],f[4])
                local seam
                if other then
                    local scale=upper and .356 or .382
                    seam=point((f[3]+other[3])*scale,(f[4]+other[4])*scale)
                else
                    seam=upper and point(.24,-.43) or point(.38,-.94)
                end
                local z=upper and 54 or 51
                triangle(wings,index+1,origin,previous,tip,palette[upper and 4 or 3],z+1)
                triangle(wings,index+2,origin,tip,seam,palette[upper and 2 or 1],z)
                previous=seam
                index=index+2
            end
        end
        local wasVisible=wings.live
        wings.live=true
        for side=-1,1,2 do
            local x=p.X+side*.48*rx+.31*ux+.49*bx
            local y=p.Y+side*.48*ry+.31*uy+.49*by
            local z=p.Z+side*.48*rz+.31*uz+.49*bz
            local dr=side*cos(sweep)*size*3.2
            local db=sin(sweep)*size*3.2
            local du=rise*size*3.2
            local ox,oy=screen(x,y,z)
            local endX,endY=screen(x+rx*dr+bx*db+ux*du,y+ry*dr+by*db+uy*du,z+rz*dr+bz*db+uz*du)
            local topX,topY=screen(x+ux*size*2,y+uy*size*2,z+uz*size*2)
            if not (ox and endX and topX) then hide(wings) return end
            local u,v,a,b=(endX-ox)/3.2,(endY-oy)/3.2,(topX-ox)*.5,(topY-oy)*.5
            local prev=wings[side<0 and "left" or "right"]
            if not wasVisible or not prev or math.abs(ox-prev.x)+math.abs(oy-prev.y)
                +math.abs(u-prev.u)+math.abs(v-prev.v)+math.abs(a-prev.a)+math.abs(b-prev.b)>.24 then
                local off=side<0 and 0 or 30
                local origin=positionVector(ox,oy)
                fan(flights,origin,ox,oy,u,v,a,b,off,false)
                fan(coverts,origin,ox,oy,u,v,a,b,off+18,true)
                wings[side<0 and "left" or "right"]={x=ox,y=oy,u=u,v=v,a=a,b=b}
            end
        end
    end
    local rig={}
    -- Sample the same visible rig as the hat. Never mix a skin position with a stale root yaw.
    local function shoulders(ent,me,chest,head)
        local get=ent.get_player_hitbox_position
        local left=optionalRead(get,me,"left_arm")
        local right=optionalRead(get,me,"right_arm")
        if not (left and right) then return end
        local x,y,z=right.X-left.X,right.Y-left.Y,right.Z-left.Z
        local d=math.sqrt(x*x+y*y+z*z)
        if not (d>.35 and d<6) then return end
        x,y,z=x/d,y/d,z/d
        local a,b,c=head.X-chest.X,head.Y-chest.Y,head.Z-chest.Z
        local h=x*a+y*b+z*c
        a,b,c=a-h*x,b-h*y,c-h*z
        local len=math.sqrt(a*a+b*b+c*c)
        if not (len>.25 and len<4 and b>0) then return end
        a,b,c=a/len,b/len,c/len
        return {RightVector=v3(x,y,z),UpVector=v3(a,b,c)}
    end
    local function livePose(now)
        local ent=entity or {}
        local me=optionalRead(ent.get_local_player)
        if not players and game then players=optionalRead(game.GetService,game,"Players") end
        local player=players and players.LocalPlayer
        local model=player and player.Character
        if not me then me=player end
        if model~=rig.model or now>=(rig.refresh or 0) then
            local function find(name)
                return model and optionalRead(model.FindFirstChild,model,name)
            end
            rig.model,rig.refresh=model,now+.35
            rig.head=find("Head")
            rig.root=find("UpperTorso") or find("Torso") or find("HumanoidRootPart")
            rig.human=model and optionalRead(model.FindFirstChildOfClass,model,"Humanoid")
        end
        if rig.human and type(rig.human.Health)=="number" and rig.human.Health<=0 then return end
        local p=me and optionalRead(ent.get_player_hitbox_position,me,"head")
        if not rig.head and not p and (not me or optionalRead(ent.is_alive,me)~=true) then return end
        local chest=(settings.wings or not p) and me and optionalRead(ent.get_player_hitbox_position,me,"chest")
        p=p or (rig.head and rig.head.Position)
        local base=me and not p and optionalRead(ent.get_player_position,me)
        if not p and (chest or base) then
            local row=chest or base
            p={X=row.X,Y=row.Y+(chest and 1.35 or 1.55),Z=row.Z}
        end
        if not p then return end
        local frame=rig.root and rig.root.CFrame
        if settings.wings and chest and v3 and math.abs(chest.Y-p.Y)>.3 then
            frame=shoulders(ent,me,chest,p) or frame
        end
        if settings.wings and not frame and me and ent.get_player_angles_deg then
            local ok,_,yaw=pcall(ent.get_player_angles_deg,me)
            if ok and type(yaw)=="number" then
                local angle=math.rad(yaw)
                frame={RightVector={X=cos(angle),Z=-sin(angle)}}
            end
        end
        local pos=chest or (rig.root and rig.root.Position) or base
        if not pos or math.abs(pos.Y-p.Y)<.3 then pos={X=p.X,Y=p.Y-1.42,Z=p.Z} end
        return p,{Position=pos,CFrame=frame},rig.head and rig.head.Size and rig.head.Size.Y*.5 or .5
    end
    local function conceal()
        parkAll()
        hide(hat) hide(wings)
    end
    local function previewLayout()
        local sw,sh=width,height
        if sw<=0 and api.screen_size then sw,sh=api.screen_size() end
        if not sw or not sh or sw<=0 or sh<=0 then sw,sh=1280,720 end
        local scale=math.min(34,sw/44,sh/27)
        local mx=optionalRead(ui and ui.menu_position)
        local space=type(mx)=="number" and mx or 0
        if space>165 then
            scale=math.min(scale,(space-12)/12)
            return {x=space*.5,y=sh*.5+scale,s=scale}
        end
        return {x=sw*.5,y=scale*4.4+5,s=scale}
    end
    local previewHead,previewRoot,previewEye={X=0,Y=1.48,Z=0},{Position={X=0,Y=0,Z=0}},{X=0,Y=5,Z=10}
    local served,previewOff,wasLive,low=false,false,false,false
    local function update(now)
        if not settings.chinaHat and not settings.wings then
            if wasLive then conceal() wasLive=false end
            nextFrame=0
            return
        end
        if now<nextFrame then return end
        wasLive=true
        cam=workspace and workspace.CurrentCamera
        projectWorld=api.world_to_screen or (renderer and renderer.world_to_screen)
        local menuOpen=optionalRead(ui and ui.is_menu_open)
        local showPreview=settings.previewGear and menuOpen and (not refreshPage or selector:get()=="Visual")
        local p,root,lift,eye,host
        preview=nil
        if fps>0 and fps<32 then low=true elseif fps>41 then low=false end
        local animate=settings.gearMotion and not low
        nextFrame=now+(showPreview and .0499 or (settings.wings and 0 or (native and .0153 or .0332)))
        if showPreview then
            preview=previewLayout()
            p,root,lift,eye=previewHead,previewRoot,.5,previewEye
            if native and not previewOff then
                local ok,panel=pcall(previewHost,preview)
                if ok then host=panel else previewOff=true end
            end
        else
            if view.open then view.gui.Enabled=false view.open=false end
            p,root,lift=livePose(now)
            eye=cam and cam.CFrame and cam.CFrame.Position
            if not p or not v3 then conceal() return end
            if eye and (eye.X-p.X)^2+(eye.Y-p.Y)^2+(eye.Z-p.Z)^2<2.25 then
                conceal()
                return
            end
            eye=eye or {X=p.X,Y=p.Y+4,Z=p.Z+10}
            if native then host=cam end
        end
        if host then
            local ok,err=pcall(solid,host,p,root,lift,now,animate)
            if ok then
                if not served then hide(hat) hide(wings) served=true end
                return
            end
            discardNative()
            native=false
            status("Using projected accessories. "..tostring(err))
        end
        if served then parkAll() served=false end
        if not preview and not (projectWorld or (cam and cam.WorldToViewportPoint)) then
            hide(hat) hide(wings)
            return
        end
        if direct and not api.triangle then
            status("Filled rendering unavailable")
            return
        end
        initFallback()
        if settings.chinaHat then drawHat(p,lift,eye,now,animate) else hide(hat) end
        if settings.wings then drawWings(root,now,animate) else hide(wings) end
    end
    local function frame(now)
        update(now)
        if direct and api.triangle and not served then flush(hat) flush(wings) end
    end
    solver.accessories=function(now)
        local ok,err=pcall(frame,now)
        if not ok then
            pcall(conceal)
            rig.refresh=0
            if not direct and api.triangle then
                clear(hat) clear(wings)
                direct=true
                hat,wings={},{}
                nextFrame=0
            else
                nextFrame=now+.5
            end
            status(tostring(err))
        end
    end
    solver.removeAccessories=function()
        discardNative()
        clear(hat) clear(wings)
        solver.accessories=nil
    end
end
solver.installAccessories()
solver.installAccessories=nil


local function drawOverlays(now)
    if not hasDrawing or width <= 0 or height <= 0 then return end
    local menuOpen = ui and ui.is_menu_open and ui.is_menu_open()
    local drawCross = settings.crosshair and not menuOpen and (settings.antiAim or settings.resolver)
    local centerX, centerY = width * 0.5, height * 0.5
    local fit = math.max(0.65, math.min(1, width / 900, height / 570))
    solver.hudFrame(now,menuOpen)

    if drawCross then
        local binds = settings.antiAim and TANK_KEY .. " TANK" or ""
        if settings.resolver then
            local nextBind = RESOLVER_KEY .. " RESOLVER"
            binds = binds == "" and nextBind or binds .. "  /  " .. nextBind
        end
        setText(indicator[4], binds)
        local state=settings.antiAim and movementLabel:upper() or ""
        if settings.resolver and solver.indicators and solver.status~="" then
            state=state..(state~="" and "  /  " or "")..solver.status
        end
        setText(indicator[5],state)
        if settings.resolverFeedback and settings.resolver then
            setText(indicator[6], string.format("HIT %d  /  ANGLE MISS %d", feedback.hits, feedback.misses))
        end
    end
    for index, item in ipairs(indicator) do
        local alpha = 1
        if index == 1 then alpha = antiAimSide == -1 and 1 or 0.36 end
        if index == 2 then alpha = antiAimSide == 1 and 1 or 0.36 end
        if drawCross then positionOverlay(item, centerX, centerY, fit) end
        local visible = drawCross and (index ~= 4 or not settings.keysHud) and (index ~= 6 or (settings.resolverFeedback and settings.resolver))
        setOverlay(item, visible, alpha)
    end

    local anchored = settings.peek and guide.anchor ~= nil and not menuOpen
    local mark = anchored and settings.peekMarker and guide.px ~= nil
    if mark then
        positionOverlay(originRing, guide.px, guide.py, fit)
        positionOverlay(originText, guide.px, guide.py, fit)
    end
    setOverlay(originRing, mark, 0.82)
    setOverlay(originText, mark, 0.9)
    local status = not menuOpen and excursion.status
    local showAI = type(status) == "string"
    if showAI and peekPlate then
        local side = status == "< LEFT" and -1 or status == "RIGHT >" and 1 or 0
        local offset = status == "SCAN" and math.sin(now*4)*78 or side*78
        positionOverlay(peekPlate,centerX,centerY,fit)
        positionOverlay(peekLine,centerX+(offset-15)*fit,centerY,fit)
    end
    setOverlay(peekPlate,showAI,0.68)
    setOverlay(peekLine,showAI,0.86)
    local distance = showAI or anchored and settings.peekDistance and guide.distance ~= nil
    if distance then
        local label = status and ("AI PEEK  /  " .. status) or "PEEK"
        if anchored and settings.peekDistance and guide.distance then
            label = label .. string.format("  /  %.1f studs",guide.distance)
        end
        setText(distanceText, label)
        positionOverlay(distanceText, centerX, centerY, fit)
    end
    setOverlay(distanceText, distance, 0.92)
end

-- Shared loading screen. The artwork is the original 2x4 Braille dot grid.
function solver.startIntro()
    if not (game and Instance and UDim2 and Color3 and Enum) then return end
    local gui, tickIntro
    local function close()
        local old=gui
        gui=nil
        if old then pcall(function() old:Destroy() end) end
    end
    local function build()
        local players=game:GetService("Players")
        local player=players.LocalPlayer
        local parent=player and player.FindFirstChildOfClass and player:FindFirstChildOfClass("PlayerGui") or game:GetService("CoreGui")
        local name="GothicDeadLoadingV1"
        if parent.FindFirstChild and parent:FindFirstChild(name) then return end
        gui=Instance.new("ScreenGui")
        gui.Name=name
        gui.IgnoreGuiInset=true
        gui.ResetOnSpawn=false
        gui.DisplayOrder=100000
        pcall(function() gui.ScreenInsets=Enum.ScreenInsets.None end)
        gui.Parent=parent
        local graphite=Color3.fromRGB(15,14,22)
        local dim=0.76
        local white=Color3.fromRGB(245,245,249)
        local function frame(host,z,tint)
            local f=Instance.new("Frame")
            f.BackgroundColor3=tint
            f.BorderSizePixel=0
            f.ZIndex=z
            f.Size=UDim2.new(1,0,1,0)
            f.Parent=host
            return f
        end
        local base=frame(gui,1,graphite)
        base.BackgroundTransparency=1
        local function layer(name)
            local f=frame(base,2,white)
            f.Name=name
            f.BackgroundTransparency=1
            f.Visible=false
            return f
        end
        local art=layer("Skeleton")
        -- All segments share the original 120 x 256 coordinate system.
        local bones={}
        for i=1,8 do
            local piece=frame(art,3,white)
            piece.Name="Bone "..i
            piece.BackgroundTransparency=1
            piece.Visible=false
            bones[i]=piece
        end
        local function segment(x,y)
            if y<55 then return 8 end
            if y<97 and x<17 then return 7 end
            if y<95 and x>=69 then return 6 end
            if y<95 then return 5 end
            if x<43 then return y<161 and 4 or 1 end
            if x>=92 then return 3 end
            return 2
        end
        local title=layer("gothicad3ath.lua")
        title.AnchorPoint=Vector2.new(0.5,0.5)
        title.Position=UDim2.new(0.5,0,0.81,0)
        local function fadeLayer(group,alpha)
            local level=math.floor(alpha*32+0.5)
            if group.level==level then return end
            group.level=level
            group.host.Visible=level>0
            if level==0 then return end
            local transparency=1-level/32
            for _,piece in ipairs(group.lines) do piece.BackgroundTransparency=transparency end
        end
        local function textLine(value,face,y)
            local t=Instance.new("TextLabel")
            t.BackgroundTransparency=1
            t.TextTransparency=1
            t.Text=value
            t.Font=face
            t.TextColor3=white
            t.ZIndex=5
            t.AnchorPoint=Vector2.new(0.5,0.5)
            t.Position=UDim2.new(0.5,0,y,0)
            t.Size=UDim2.new(0.98,0,0.1,0)
            t.Parent=base
            return t
        end
        local credit=textLine("created by gothicadeath.com",Enum.Font.Gotham,0.873)
        local layers={
            {host=art,lines={},data="460102014502010d460201014902020243030208470302014b03020141040209470401014c04020140050109460501024d0501023e0602093c0702094e07010d3b0801093a09010949090401380a0209460a0121470a03014c0a0201370b0109430b0101470b01014d0b0101350c0209340d0109410d0101330e0109310f020a301001083c1001012f1101072e120106471201122c1302042b14010324150409281501012a150102351501012216020b4f160107211701142018013b28180307331802011f19013a2b190107351903011e1a01392c1a0206381a02014e1a010e2e1b01073b1b02011d1c01362f1c01073d1c02011c1d0135301d01083f1d0101241e0101261e0201401e01011b1f0132311f0107411f01012d20010132200107422001021a21012f222101034321010324220107332201061924012b3424010d442401044d24010725250103452501092626010122270101352702092d2801043728010818290125232901012c29010332290208382901084c2901062e2a0204302a0201392a0105172b0121242b06052b2b0101312b01053a2b0104162c011e232c01052a2c0104302c01013b2c0103442c0106222d01033c2d01034b2d0104152e010b2f2e02013d2e0117142f010b212f0103302f01011330010c24300402283001012d300103353001013e3001072b3101032f31010137310101433101044a3101051232010b22320102253201012e320102303202023532010123330201323303021134010b243402013134010135340103423401041035010b3335020136350702493501024b3601022137011c3637020239370401413701030f38010a2238031a2e3801023138010238380105393801023b380201483801074c380102253901192a3904012f390101353902023c39010e403901050e3a0109283a0201343a01014d3a0101153b010c353b0101373b0104473b01044e3b01050d3c010a2b3c0802363c01033f3c0104493c0106573c0602293d0202333d03023b3d010c4a3d0206553d02015d3d01030c3e010a3e3e0104463e0103543e01015c3e01015e3e0103143f0105283f01073a3f010c4c3f0101533f01015f3f01030b40010a29400a015240010360400104294101062a410301454101024d4101015441030b574103045c4101110a42010a264201102a4201013942010b4c420101514201055b4201136142010a274301024b4301014f4302015d43010c2f4401013844010b444401064c4402054e44010350440109094501092a45030130450301464505024b450101574502025e4501062a4601013746010b45460104084701092747010b3547020c4347010446470202484701014b470105574701025a470112284801192c4803122f4805014a4801054f48010a29490312494901064c490102074a0108314a0401424a0103484a01062f4b0112344b010c474b01064e4b0134534b010f624b0103324c020d414c0103464c0106544c0109554c0104064d0108304d020b454d01064d4d0131404e010a444e0107054f0108434f01074c4f012e524f0120594f010d415002063f51010f4b51012b6451010222520201515201210453010727530112355301023e53010b4a5301275853010b495401255054012d65540102265501103d56010841560101485601244f56012a25570110575701096657010203580105345801013c58010647580122605802283159010135590101465901212c5a0101365a02013b5a0103565a0109675a0103245b010f295b01062a5b0102385b0201455b011e025c01042c5c0301305c05013a5c0101445c011b555c010a235d01132b5d01042d5d0102345d0401365e0501405e010a435e0118545e010b5f5e0125685e0103225f0111315f0103425f0115535f010c625f011f016001042160010f2a6001012c6001012e600302326003023b6003014160011013610203156101012d610101356101023d6101076961010310620302166202012062010b366201013e6202010f63010518630201376303015e6301216363011a1164020213640101196401011f64010828640106366401021a650101296509013b6501063c6501013e6501056a650104116601011b6601011e6601052e6606011c67020133670203356701013a670101106805011d680102396801025d68011c646801131169060129690101356904016b690104126a0101146a0302256a01012a6a0601336a0101376a0103386a01013f6a0103136b0101176b0203246b0106286b010d296b02032b6b01012e6b0201326b01013c6b01045c6b0119146c0101166c0103196c0104276c0106306c0202386d01065b6d0116656d010c6c6d0105186e01011a6e0203256e0203296e0103316e0201406e0106176f01011c6f0104326f02023d6f01065a6f0114187001013470017639700106197101011b71016a1d7101032671010133710170597101121a7201011e72016d327201683572016e3a7201066d7201051f7301033e7301035873010f1c7401692074016d297401023674016c41740101577401111a7501621d75016a217501033b750105427601015676010e6e7601051f7701692277010237770168417701031978015a2378020c277801023f7802012179012125790107267901033f790101427901015579010a187a0151227a0118317a0159437a01043c7b01613e7b0102447b02016f7b0104447c0101177d0147387d01623a7d02603d7d0101427d0101467d0401397e0160407e0201457e01014a7e0102517e0103547e01053f7f0101447f015f527f0203687f0307707f01041680013c308001493d80025b45800101488001014b80010160800102668002066b8001073f81015a4381015c498101014c810101648102046c810107408202594e82010153820101638201036d820106428301594583015c508301016183020271830103238401064684065c52840101588401025f8402016e8401032f8501384c85015f54850101618501011586012b4d86025e55860101598601046a8601017286010256870201678703014f880119588801015a88010968880302508901166d89020273890101518a0113698a032b6f8a0318748a0101528b02106c8b01276e8b0121728b0114548c010e6d8c0123558d010c738d010d768d0101568e010a578f0107748f0105778f010714900111589002036890015b5893010267940157769601042e97010c62970102669701546198010465990152609a0105759a0104529b01015f9b0107649c014f5e9d01085d9e0145639e014c749e01035ca0014262a001495ba101406fa2010770a2010373a2013759a3023b61a3014558a5013860a5014256a6023672a6013455a701355fa7013f54a8013553a901355ea9013c71aa013152ab01354fac013770ad012f50ae02336fb0012d74b101286eb3012c69b501356ab501056db6012d6cb9012d6bbb012d6abe012b75c1011821ce011876d101083ddb010141db010122dc01115ade010147e0050148e1040150e1010149e203014ae3020135e4010623e6010e36e9010524ec010d37ec010538f0010425f3010939f301043af5010426f701073bf8010627fa01043cfa010228fb02042afc02033afc01022cfd040234fd040238fd020130fe0401",width=120,height=256},
            {host=title,lines={},data="3700020247000202490001016b000105b2000202ce000202d0000101310101023601011a6c01010582010304ac010102b101011ac8010202cd01011b320202023502011a37020101470201026d0202058102010585020202ad020202b002011ab2020101ca020119cc02011ace0201012b03011934030119460301016f0301177f03020587030202a6030119af030119c9030101cb0301182a04011833040117700402057e0401038504010189040207a5040118ae04011729050116720501057d05010182050201880501088b050105a40501162806011573060205820601018c060101a3060115090702041c070104270701143c070117450702145307020560070204750701147907010296070204a2070114b7070117d6070213e0070115ed070204070802020b080204120801041a0802021d080203260801022c0803023b0801043d080115440801124708011351080212550802055f080103620803046708010276080112780801118708010895080103980803049d080102a1080102a7080302b6080104b8080115d508010fd8080213de080210e1080213ec080103ef080304f4080102040903110d09021210090203180902111f0903113a0901023e090113430901024809010250090111570901025c090301650902136d0902117009010177090111920903019b090213b5090102b9090113d4090101da090101dd090101e3090101e9090301f2090213030a0110080a01010f0a0113160a0210220a010f380a02013f0a01104f0a01105c0a01026c0a0110860a0105920a0102b30a0201ba0a0110d30a0101e90a01020a0b01011e0b0101370b02015d0b0103850b0104890b0101930b0103b20b0201ea0b01030c0c010d630c020e830c0202990c020ef00c020e5e0d0103800d0301940d0103eb0d0103880e02045d0f010d5f0f02018a0f0209930f010d950f0201ea0f010dec0f02015c10010b601002018c1001079210010b96100201e910010bed1002016211010198110101ef1101015b120108891201088d12010391120108e81201087e1302055a1401057d1401048014010690140105e71401057c150102811501060b160101821602051a170204321701034e17010353170105581701015e170104621701027017020484170105881701039417010498170102ad170103c1170105dd170101eb170104ef17010207180104101801081c1802042c1801032e180102371801024a18010154180203571801015f180103611801016718010369180101721802047f180101851801038a18010195180103971801019d1801039f180101a7180103a9180102b2180102c0180103c2180103c9180102ce180302da180202dc180101df180103e4180102ec180103ee180101f4180103f618010108190102151901011e190102261901012d19010131190101481902015619010160190101681901016b1901017419010286190202961901019e190101a1190101a8190101ac190101bf190101c3190101e3190101ed190101f5190101051a0201111a01051f1a01013b1a0105481a0101521a0101641a01019a1a0101b61a0105ce1a0201d71a0101f11a01010e1b0101121b0103461b0101541b0101831b0101d81b0101e11b0101061d08033a1d0102b51d0102051e01030e1e0202391e0102b41e0102041f0102371f0201b21f0201032001010c20030135200301b020030134210201af210201",width=247,height=34}
        }
        local index=1
        local cursor,started,ready,w,h=1,os.clock(),nil,0,0
        local function smooth(t)
            t=math.max(0,math.min(1,t))
            return t*t*(3-2*t)
        end
        local function step()
            local now=os.clock()
            local elapsed=now-started
            if elapsed>9 then close() return end
            local size=base.AbsoluteSize
            if size.X<=0 or size.Y<=0 then return end
            if w~=size.X or h~=size.Y then
                w,h=size.X,size.Y
                local height=math.min(h*0.68,w*1.65)
                art.Size=UDim2.new(0,height*120/256,0,height)
                art.AnchorPoint=Vector2.new(0.5,1)
                local tw=math.min(w*0.82,h*0.535,610)
                title.Size=UDim2.new(0,tw,0,tw*34/247)
                credit.TextSize=math.floor(math.min(21,h*0.022,w*0.052))
            end
            if not ready then
                base.BackgroundTransparency=1-dim*smooth(elapsed/0.38)
                for i=1,96 do
                    local group=layers[index]
                    if not group then break end
                    local data=group.data
                    local code=data:sub(cursor,cursor+7)
                    local x,y=tonumber(code:sub(1,2),16),tonumber(code:sub(3,4),16)
                    local dx,dy=tonumber(code:sub(5,6),16),tonumber(code:sub(7,8),16)
                    local host=group.host
                    if host==art then host=bones[segment(x+dx*.5,y+dy*.5)] end
                    local line=frame(host,3,white)
                    group.lines[#group.lines+1]=line
                    line.Position=UDim2.new(x/group.width,0,y/group.height,0)
                    line.Size=UDim2.new(dx/group.width,0,dy/group.height,0)
                    cursor=cursor+8
                    if cursor>#data then index,cursor=index+1,1 end
                end
                if layers[index] or elapsed<0.38 then return end
                ready=now
            end
            local t=now-ready
            if t>=3.25 then close() return end
            local exit=smooth((t-2.28)/0.46)
            local remaining=1-exit
            art.Position=UDim2.new(.5,0,.735-.012*exit,0)
            -- Gravity, short rebound, then settle. At rest every offset is exactly zero.
            for i,bone in ipairs(bones) do
                local age=t-(i-1)*.077
                if age>=0 and not bone.Visible then bone.Visible=true end
                if age>=0 and (age<.56 or not layers[1][i]) then
                    local fall=math.min(1,age/.41)
                    local lift=1-fall*fall
                    local bounce=math.clamp((age-.41)/.15,0,1)
                    local rise=.022*4*bounce*(1-bounce)
                    local side=i%2==0 and 1 or -1
                    bone.Position=UDim2.new(side*.09*lift,0,-1.12*lift-rise,0)
                    if age>=.56 then layers[1][i]=true end
                end
            end
            local fade=smooth((t-2.74)/0.51)
            base.BackgroundTransparency=1-dim*(1-fade)
            fadeLayer(layers[1],remaining)
            fadeLayer(layers[2],smooth((t-1.13)/.34)*remaining)
            credit.TextTransparency=1-smooth((t-1.45)/.32)*remaining
        end
        if task and task.delay then task.delay(6.1,close) end
        tickIntro=function(shutdown)
            if shutdown then close() return end
            if not gui then return end
            local ok,err=pcall(step)
            if not ok then close() log("Intro: "..tostring(err)) end
            return gui~=nil
        end
    end
    local ok,err=pcall(build)
    if not ok then close() log("Intro: "..tostring(err)) return end
    return tickIntro
end
solver.gothicIntro=solver.startIntro()
solver.startIntro=nil

local menuWasOpen, nextMenuCheck = false, 0
-- Adapted from 44444.txt. Keep one owner for movement, player flags and drawings.
function solver.installExtras()
    settings.opossum=true
    settings.basicInfo=true
    settings.nade=true
    settings.nadeMode=1
    settings.nadeSpeed,settings.nadeGravity,settings.nadePitch=60,20,10
    settings.nadeBounce,settings.nadeTime=0,3
    settings.customStop,settings.stopHold=false,160
    if hasSafePoint and entity and entity.get_anim_state then
        toggleControl(resolverExtra,"Opossum analysis","opossum",function(on)
            settings.opossum=on
            clearFocus(os.clock())
        end)
    end
    toggleControl(visualSection,"Basic indicators","basicInfo")
    toggleControl(visualSection,"Nade helper","nade")
    modeControl(visualSection,"Trajectory","nadeMode",{"3D","2D","Both"})
    sliderControl(visualSection,"Throw speed","nadeSpeed",20,300," st/s")
    sliderControl(visualSection,"Gravity","nadeGravity",5,100," st/s2")
    sliderControl(visualSection,"Pitch offset","nadePitch",-20,20," deg")
    sliderControl(visualSection,"Max bounces","nadeBounce",0,5,"")
    sliderControl(visualSection,"Flight time","nadeTime",1,6," s")
    local heldHum,walk,untilTime,cool=nil,nil,0,0
    local function release()
        if heldHum and heldHum.WalkSpeed==0 then heldHum.WalkSpeed=walk end
        heldHum,walk=nil,nil
    end
    solver.restoreStop=release
    solver.stopShot=function(now)
        cool=now+.25
        release()
    end
    toggleControl(peekSection,"Custom AutoStop","customStop",function(on)
        settings.customStop=on
        if not on then release() end
    end)
    sliderControl(peekSection,"Max stop time","stopHold",50,350," ms")
    local checkAt,checked,ready=0,nil,false
    local function stop(now,gun,name)
        if solver.hopping or not settings.customStop or now<cool or not name or name:find("knife",1,true)
            or name:find("bomb",1,true) or aimUsers.jump or aimUsers.peek or solver.peekHeld()
            or solver.peekMoving or excursion.goal or optionalRead(input and input.is_typing)
            or not optionalRead(movement and movement.is_grounded)
            or optionalRead(weapon and weapon.is_reloading)
            or (type(gun)=="table" and (gun.is_reloading or gun.ammo==0))
            or optionalRead(weapon and weapon.get_ammo)==0 then return release() end
        local r=solver.focus
        local target=optionalRead(rage and rage.get_target)
        local player=target and (target.player or playerFor(target.slot))
        if not player or optionalRead(entity.is_alive,player)==false then
            checked=nil
            return release()
        end
        if r and r.player==player and not r.dead and solver.lethal and settings.linkRage
            and settings.bodyFallback>0 and now<(solver.nextDamage or 0) then
            ready,checked,checkAt=r.lethal,player,solver.nextDamage
        elseif checked~=player or now>=checkAt then
            checked,checkAt=player,now+.06
            ready=optionalRead(lethalChest,{player=player})==true
        end
        if not ready then return release() end
        local char=game:GetService("Players").LocalPlayer.Character
        local hum=char and char:FindFirstChildOfClass("Humanoid")
        if heldHum and (heldHum~=hum or now>=untilTime or heldHum.WalkSpeed~=0) then
            cool=now+.25
            return release()
        end
        if not hum or not hum.Health or hum.Health<=0 then return release() end
        if not heldHum then
            if hum.WalkSpeed<=0 or (optionalRead(movement.get_speed) or 0)<1 then return end
            heldHum,walk,untilTime=hum,hum.WalkSpeed,now+settings.stopHold*.001
            hum.WalkSpeed=0
        end
        local root=char:FindFirstChild("HumanoidRootPart")
        local v=root and root.AssemblyLinearVelocity
        if v and (math.abs(v.X)+math.abs(v.Z))>.1 then root.AssemblyLinearVelocity=Vector3.new(0,v.Y,0) end
    end
    local row=overlay("Text",0,0,12,0,WHITE,"",true)
    local nextInfo=0
    local function info(now,show)
        if not row then return end
        if not show or not settings.basicInfo then setOverlay(row,false) return end
        if now>=nextInfo then
            nextInfo=now+.1
            local dt=optionalRead(rage and rage.is_dt_active)
            local charged=optionalRead(rage and rage.is_dt_charged)
            local dmg=optionalRead(rage and (rage.get_min_damage or rage.get_min_dmg))
            local md=optionalRead(rage and rage.is_min_dmg_override)
            local text=dt~=nil and ("DT "..(dt and (charged and "READY" or "ON") or "OFF")) or ""
            if type(dmg)=="number" then text=text..(text~="" and "   /   " or "")..(md and "MD " or "DMG ")..math.floor(dmg+.5) end
            if heldHum then text=text.."   STOP" end
            setText(row,text)
        end
        local fit=math.max(.65,math.min(1,width/900,height/570))
        local y=settings.crosshair and (settings.antiAim or settings.resolver) and (settings.resolverFeedback and 91 or 75) or 26
        if excursion.status then y=121 end
        positionOverlay(row,width*.5,height*.5+y*fit,fit)
        setOverlay(row,row.text~="" and width>0,1)
    end
    local lines,points,contacts={}, {}, {}
    local used,count,land,flight,rp,lastChar,nextSim=0,0,nil,0,nil,nil,0
    local label=overlay("Text",0,-21,13,0,WHITE,"",true)
    local dot=overlay("Circle",0,0,4,0,WHITE)
    if dot then dot.draw.Filled=true end
    local function trim(n)
        for i=n+1,used do setOverlay(lines[i],false) end
        used=n
        if n==0 then setOverlay(label,false) setOverlay(dot,false) end
    end
    local job,back,flags=nil,{},{}
    local function hide()
        job=nil
        trim(0)
        count,nextSim=0,0
    end
    local lastPos,lastVel,refreshAt,gravity,duration,bounces
    local function simulate(cam,now)
        local cf=cam.CFrame
        local dir=cf.LookVector
        local rad=math.rad(settings.nadePitch)
        if cf.UpVector then dir=dir*math.cos(rad)+cf.UpVector*math.sin(rad) end
        local char=game:GetService("Players").LocalPlayer.Character
        if not rp then
            rp=RaycastParams.new()
            rp.FilterType=Enum.RaycastFilterType.Exclude
            rp.RespectCanCollide=true
        end
        if lastChar~=char then
            rp.FilterDescendantsInstances=char and {char} or {}
            lastChar=char
        end
        local eye=optionalRead(client.eye_position)
        if not eye or not eye.X then eye=cf.Position end
        local pos=eye+dir*13-Vector3.new(0,1,0)
        local v=dir*settings.nadeSpeed+(optionalRead(movement and movement.get_velocity) or Vector3.new(0,0,0))
        if count>0 and now<refreshAt and gravity==settings.nadeGravity and duration==settings.nadeTime
            and bounces==settings.nadeBounce and (pos-lastPos).Magnitude<.02 and (v-lastVel).Magnitude<.1 then return end
        lastPos,lastVel,refreshAt=pos,v,now+.20
        gravity,duration,bounces=settings.nadeGravity,settings.nadeTime,settings.nadeBounce
        job={pos=pos,v=v,gv=Vector3.new(0,-gravity,0),left=bounces,n=1,t=0}
        back[1]=pos
    end
    local function advance(now)
        local j=job
        local pos,v,gv=j.pos,j.v,j.gv
        local start=os.clock()
        local limit=fps<38 and 12 or 24
        for i=1,limit do
            local dt=math.min(1/16,duration-j.t)
            local delta=(v+gv*(dt*.5))*dt
            local hit=workspace:Raycast(pos,delta,rp)
            local elapsed=hit and dt*math.clamp((hit.Position-pos).Magnitude/math.max(.0001,delta.Magnitude),0,1) or dt
            j.t=j.t+elapsed
            v=v+gv*elapsed
            pos=hit and hit.Position or pos+delta
            j.n=j.n+1
            back[j.n],flags[j.n]=pos,hit~=nil
            local done=j.t>=duration-1e-6 or j.n>=105
            if hit and not done then
                if j.left<=0 or not hit.Normal then done=true
                else
                    j.left=j.left-1
                    local normal=hit.Normal
                    v=(v-normal*(2*v:Dot(normal)))*.4
                    pos=pos+normal*.05
                    done=v.Magnitude<2
                end
            end
            if done then
                points,back=back,points
                contacts,flags=flags,contacts
                count,flight,land=j.n,j.t,points[j.n]
                job=nil
                return
            end
            if i>=4 and os.clock()-start>.0007 then break end
        end
        j.pos,j.v=pos,v
    end
    local function drawPath(now)
        local cam=workspace and workspace.CurrentCamera
        if not cam or not RaycastParams or not workspace.Raycast then return hide() end
        if not job and (now>=nextSim or count==0) then
            simulate(cam,now)
            nextSim=now+1/(fps<38 and 14 or 24)
        end
        if job then advance(now) end
        if count==0 then return end
        local world=settings.nadeMode~=2 and render3d and render3d.line and render3d.sphere
        local screen=(not world or settings.nadeMode~=1) and hasDrawing and render and render.world_to_screen
        local stride=math.max(1,math.ceil((count-1)/28))
        local n,prev,x,y=0,1,nil,nil
        if screen then x,y=screen(points[1]) end
        for i=2,count do
            if i-prev>=stride or contacts[i] or i==count then
                local k=i/count
                local color=Color3.fromRGB(148+107*k,85+127*k,255)
                if world then
                    render3d.line(points[prev],points[i],color,2,.1,true)
                    if contacts[i] or i==count then render3d.sphere(points[i],i==count and .45 or .2,color,.2,true) end
                end
                if screen then
                    local a,b=screen(points[i])
                    if x and y and a and b then
                        n=n+1
                        if not lines[n] then
                            lines[n]=overlay("Line",0,0,0,0,color)
                            lines[n].draw.Thickness=2
                        end
                        local ln=lines[n]
                        ln.draw.Color=color
                        ln.draw.From,ln.draw.To=positionVector(x,y),positionVector(a,b)
                        setOverlay(ln,true,1)
                    end
                    x,y=a,b
                end
                prev=i
            end
        end
        trim(n)
        if x and y then
            positionOverlay(dot,x,y,1)
            positionOverlay(label,x,y,1)
            setText(label,string.format("%.1fs",flight))
            setOverlay(dot,true,1) setOverlay(label,true,1)
        else setOverlay(dot,false) setOverlay(label,false) end
    end
    local keywords={"grenade","nade","flash","smoke","molotov","incendiary","decoy","frag"}
    local gunAt,gun,name,isNade=0,nil,nil,false
    local nextLife,alive=0,true
    local function update(now)
        if now>=nextLife or settings.customStop then
            local me=optionalRead(entity and entity.get_local_player)
            alive=not me or optionalRead(entity.is_alive,me)~=false
            nextLife=now+.075
        end
        local live=alive and not optionalRead(ui and ui.is_menu_open)
        info(now,live)
        if not live or not (settings.customStop or settings.nade) then release() hide() return end
        if now>=gunAt or settings.customStop then
            gunAt=now+.075
            gun=optionalRead(weapon and weapon.get_active) or optionalRead(client.get_weapon)
            name=type(gun)=="table" and (tostring(gun.name or "").." "..tostring(gun.type or "").." "..tostring(gun.category or "")) or gun
            if not name or name=="  " then local me=optionalRead(entity and entity.get_local_player) name=me and optionalRead(entity.get_player_weapon_name,me) end
            name=type(name)=="string" and name:lower() or nil
            isNade=false
            if name then
                for _,word in ipairs(keywords) do
                    if name:find(word,1,true) then isNade=true break end
                end
            end
        end
        if isNade then
            release()
            if settings.nade then drawPath(now) else hide() end
            return
        end
        hide()
        stop(now,gun,name)
    end
    solver.extraFrame=function(now)
        if not safeSample(update,now) then pcall(release) hide() end
    end
end

solver.installExtras()
solver.installExtras=nil
-- Horizontal bhop: one landing request, no accumulated velocity multiplier.
function solver.installHop()
    local root,base,lastX,lastZ,hum,requested,retry
    local bind=peekSection:new_keybind("Bhop key","Hold","Space")
    local meter=overlay("Text",0,0,13,0,WHITE,"",true)
    local nextRead=0
    local jumpBody,launch,wasGrounded
    local function show(message)
        if not meter or width<=0 then return end
        positionOverlay(meter,width*.5,height*.81,1)
        setText(meter,"BHOP  /  "..message)
        setOverlay(meter,true,1)
    end
    local function down(k)
        return optionalRead(input and input.is_key_down,k)==true
    end
    local function direction(h)
        local d=h and h.MoveDirection
        if d and d.X*d.X+d.Z*d.Z>.0025 then return d end
        local x=(down("D") and 1 or 0)-(down("A") and 1 or 0)
        local z=(down("W") and 1 or 0)-(down("S") and 1 or 0)
        local camera=workspace and workspace.CurrentCamera
        local r=camera and camera.CFrame.RightVector
        if r and (x~=0 or z~=0) then
            return Vector3.new(x*r.X+z*r.Z,0,x*r.Z-z*r.X)
        end
    end
    local function release(reason)
        if reason then show(reason) else setOverlay(meter,false) end
        solver.hopping=false
        if not root then return end
        local old=root
        root=nil
        if requested and hum and hum.Parent then hum.Jump=false end
        requested=false
        if old.Parent and not old.Anchored and old.AssemblyLinearVelocity and lastX then
            local v=old.AssemblyLinearVelocity
            local speed=math.sqrt(v.X*v.X+v.Z*v.Z)
            if speed>base and v.X*lastX+v.Z*lastZ>speed*base*8 then
                old.AssemblyLinearVelocity=Vector3.new(v.X*base/speed,v.Y,v.Z*base/speed)
            end
        end
        lastX,lastZ=nil,nil
    end
    settings.bhop=true
    toggleControl(peekSection,"Bhop x10 [Space]","bhop",function(on)
        settings.bhop=on
        if not on then release() end
    end)
    solver.stopHop=release
    solver.hop=function(now)
        if not settings.bhop or optionalRead(input and input.is_typing) or optionalRead(ui and ui.is_menu_open)
            or not game or not Vector3 then return release() end
        local key=optionalRead(bind.get_key,bind) or bind.key or "Space"
        if not (optionalRead(bind.get,bind)==true or optionalRead(bind.is_active,bind)==true or down(key)) then
            if root or (meter and meter.visible) then release() end
            return
        end
        local player=game:GetService("Players").LocalPlayer
        local char=player and player.Character
        if not char then
            local me=optionalRead(entity and entity.get_local_player)
            if me then char=me.Character end
        end
        if not char then return release("NO CHARACTER") end
        local h=char:FindFirstChildOfClass("Humanoid")
        if h and (h.Health<=0 or h.Sit or h.PlatformStand) then return release("HUMANOID INACTIVE") end
        if not h then
            local me=optionalRead(entity and entity.get_local_player)
            if me and optionalRead(entity.is_alive,me)==false then return release("RESPAWNING") end
        end
        -- A custom rig can expose a differently named root through Humanoid.
        local body=(h and h.RootPart) or char:FindFirstChild("HumanoidRootPart")
        if not body and not h then
            body=char.PrimaryPart or char:FindFirstChild("RootPart")
            if body and body.AssemblyRootPart and body.AssemblyRootPart.Parent==char then
                body=body.AssemblyRootPart
            end
        end
        if not body then
            local core=char:FindFirstChild("LowerTorso") or char:FindFirstChild("Torso")
            local assembly=core and core.AssemblyRootPart
            if assembly and assembly.Parent==char then body=assembly end
        end
        if not body then return release(h and "NO ROOT" or "NO PHYSICS ROOT") end
        if body.Anchored or (body.AssemblyRootPart and body.AssemblyRootPart.Anchored) then
            return release("ROOT ANCHORED")
        end
        if not body.AssemblyLinearVelocity then return release("NO VELOCITY") end
        if root~=body or hum~=h then release() end
        local d=direction(h)
        local m=d and math.sqrt(d.X*d.X+d.Z*d.Z) or 0
        if m<.05 then return release("HOLD WASD") end
        if not root then
            solver.restoreStop()
            if h and h.WalkSpeed<=0 then return release("WALK SPEED ZERO") end
            root,hum,base,retry=body,h,h and h.WalkSpeed or 16,0
            if body~=jumpBody then jumpBody,launch=body,nil end
            wasGrounded=nil
        end
        solver.hopping=true
        local ground=optionalRead(movement and movement.is_grounded)
        if ground==nil and h then ground=h.FloorMaterial~=Enum.Material.Air end
        local v=body.AssemblyLinearVelocity
        local vertical=v.Y
        if not ground then requested=false end
        if h then
            if ground and (not requested or now>=retry) then
                h.Jump=true
                requested,retry=true,now+.12
            end
        else
            -- Sample the first ordinary take-off instead of assuming a jump height.
            if ground==nil then return release("NO GROUND DATA") end
            if not launch and not ground and wasGrounded~=false and v.Y>2 then
                launch=v.Y
            end
            if ground and launch and not requested and v.Y<=1 and now>=retry then
                vertical=launch
                requested,retry=true,now+.12
            end
            wasGrounded=ground
        end
        if now>=nextRead then
            nextRead=now+.12
            local actual=optionalRead(movement and movement.get_speed)
            if not finite(actual) then actual=math.sqrt(v.X*v.X+v.Z*v.Z) end
            show(string.format("%s%.0f / %.0f st/s",h and "" or (launch and "ROOT  " or "JUMP  "),actual,base*10))
        end
        local speed=base*10/m
        lastX,lastZ=d.X*speed,d.Z*speed
        body.AssemblyLinearVelocity=Vector3.new(lastX,vertical,lastZ)
    end
end
solver.installHop()
solver.installHop=nil


if refreshPage then refreshPage(true) end
local function paint(dt)
    if solver.gothicIntro and not solver.gothicIntro(false) then solver.gothicIntro=nil end
    local now = os.clock()
    if type(dt) ~= "number" or dt <= 0 then dt = now - lastFrame end
    lastFrame = now
    if settings.winter then solver.winterFrame(dt) end
    fps = fps + (1 / math.clamp(dt, 0.001, 1) - fps) * 0.1
    if refreshPage and now >= nextMenuCheck then
        nextMenuCheck=now+0.12
        local open = not ui or not ui.is_menu_open or ui.is_menu_open()
        if open then refreshPage(not menuWasOpen) end
        menuWasOpen=open
    end
    if solver.fireSearch then
        solver.scanFire()
        if fireRef then syncFire(now) end
    end
    readFeatureBinds()
    if settings.resolver then
        solver.step(now)
        if solver.fireKey and now-(solver.lastLive or now)>.20 then solver.fireFor(nil,now) end
    end
    if settings.antiAim and now>=(solver.motionAt or 0) then
        solver.motionAt=now+.04
        safeSample(sampleMovement)
    end
    if solver.canLag and settings.antiAim and now>=(solver.lagAt or 0) then
        solver.lagAt=now+1/64
        safeSample(solver.motionLag,now)
    end
    if canJump and settings.jumpScout and not safeSample(sampleJump) then
        pcall(requestAim,"jump",false)
    end
    if spreadCount>0 and now>=spreadUntil and settings.resolver then syncRage(now,true) end
    if now >= nextCombat then
        nextCombat = now + 0.13
        safeSample(sampleCombat, now)
    end
    if dreamReady then
        dreamPaint()
    elseif now >= nextPeek then
        nextPeek = excursion.goal and now or now + 0.04
        if not safeSample(samplePeekBind) then stopPeek("NATIVE ONLY") clearGuide() end
    end
    if hasDrawing then
        if now >= nextClock then
            nextClock = now + 0.3
            safeSample(sampleClock)
        end
        if now >= nextViewport then
            nextViewport = now + 0.35
            safeSample(readViewport)
        end
        drawOverlays(now)
    end
    if not safeSample(solver.hop,now) then pcall(solver.stopHop) end
    solver.extraFrame(now)
    if solver.accessories then solver.accessories(now) end
end

client.set_event_callback("paint", paint)
solver.connectTicks()
client.set_event_callback("shutdown", function()
    pcall(solver.stopHop)
    pcall(solver.restoreStop)
    solver.stopTicks()
    if solver.removeAccessories then solver.removeAccessories() end
    if solver.removeWinter then solver.removeWinter() end
    if solver.gothicIntro then solver.gothicIntro(true) solver.gothicIntro=nil end
    if ownsClanTag then pcall(setClanTag, false) end
    pcall(requestAim,"jump",false)
    if dreamReady then dreamShutdown() else stopPeek() end
    pcall(releaseNativePeek)
    pcall(setAntiAim, false)
    pcall(setResolver, false)
    for _, item in ipairs(drawings) do pcall(function() item.draw:Destroy() end) end
end)
if canSetClanTag then
    local ok, err = pcall(setClanTag, settings.clanTag)
    if not ok then
        settings.clanTag = false
        pcall(refreshControls)
        syncing = false
        log(tostring(err))
    end
end
-- Apply once after shutdown handlers are installed. F7 stays in control afterwards.
applyChange(solver.topSet)
log("Ready. Open gothicadeath in the native penablox sidebar.")
