local M = {}


local function is_creative(shooter)
    if (shooter.m_7500_ ~= nil) then
        return shooter:m_7500_()
    elseif (shooter.isCreative ~= nil) then
        return shooter:isCreative()
    else
        return false
    end
end

local function try_kick_player(api, shooter)
    if (is_creative(shooter)) then
        return
    end

    local reason = api:getEntityUtil():literal("§cIllegal reload attempt")

    if (shooter.f_8906_ ~= nil) then
        shooter.f_8906_:m_129507_(reason)
    elseif (shooter.connection ~= nil) then
        shooter.connection:disconnect(reason)
    end
end

function M.start_reload(api)
    try_kick_player(api, api:getShooter())
    return false;
end


local function item_stack_is_empty(stack)
    if (stack.m_41619_ ~= nil) then
        return stack:m_41619_()
    elseif (stack.isEmpty ~= nil) then
        return stack:isEmpty()
    else
        return false
    end
end

local function try_finalize(api, _arg)
    print("isEmpty:" .. tostring(item_stack_is_empty(api:getItemStack())))
    if (item_stack_is_empty(api:getItemStack())) then
        return
    end
    if (api:getAmmoAmount() == 0 and not api:hasAmmoInBarrel()) then
        local ext = api:gunsmithlib_extension()
        ext:unload_all_attachments()
        ext:discard_weapon()
    end
end

function M.shoot(api)
    api:shootOnce(api:isShootingNeedConsumeAmmo())

    print("shoot")

    if (api:getAmmoAmount() == 0 and not api:hasAmmoInBarrel()) then
        local ext = api:gunsmithlib_extension()
        print("exhaust "..tostring(ext:get_gun_id()))
        ext:async_run_delayed(try_finalize, 10, 0)
    end
end

function M.gunsmithlib_on_put_away(api)
    try_finalize(api)
end


return M