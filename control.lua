---@class LTStorage
---@field insert_on_tick {[integer]:[{entity:LuaEntity,unit_number:integer,items:ItemStackDefinition}]}
---@field pending_unit_tick {[integer]:integer}
storage = storage

local function init()
  storage.insert_on_tick = storage.insert_on_tick or {}
  storage.pending_unit_tick = storage.pending_unit_tick or {}
end

script.on_init(init)
script.on_configuration_changed(init)

script.on_event(defines.events.on_tick, function(event)
  local tasks = storage.insert_on_tick[event.tick]
  if not tasks then return end
  for _, task in pairs(tasks) do
    if task.entity.valid then
      local actual = task.entity.insert(task.items)
      if actual < task.items.count then
        task.items.count = task.items.count - actual
        task.entity.surface.spill_item_stack(task.entity.position, task.items)
      end
    end
    storage.pending_unit_tick[task.unit_number] = nil
  end
  storage.insert_on_tick[event.tick] = nil
end)

---@param event EventData.on_built_entity|EventData.on_robot_built_entity|EventData.on_entity_cloned|EventData.script_raised_revive
function built(event)
  local entity = event.created_entity or event.destination or event.entity
  local ammo_type, count = entity.name:match('^loaded[-]turrets[-]continued_.*_(.*)_(%d+)$')
  if ammo_type then
    -- don't insert into a cloned entity unless the source is also pending
    if event.name == defines.events.on_entity_cloned and not storage.pending_unit_tick[event.source.unit_number] then return end
    local tick = event.tick + settings.global["loaded-turrets-continued-load-delay-in-ticks"].value
    local list = storage.insert_on_tick[tick]
    if not list then
      list = {}
      storage.insert_on_tick[tick] = list
    end
    storage.pending_unit_tick[entity.unit_number] = tick
    table.insert(list, {
      entity = entity,
      unit_number = entity.unit_number,
      items = { name = ammo_type, count = tonumber(count) }
    })
  end
end

script.on_event(defines.events.on_built_entity, built, { { filter = "turret" } })
script.on_event(defines.events.on_robot_built_entity, built, { { filter = "turret" } })
script.on_event(defines.events.on_entity_cloned, built, { { filter = "turret" } })
script.on_event(defines.events.script_raised_revive, built, { { filter = "turret" } })

---@param event EventData.on_player_mined_entity|EventData.on_robot_mined_entity
function mined(event)
  local unit_number = event.entity.unit_number or 0
  local tick = storage.pending_unit_tick[unit_number]
  if not tick then return end
  local tasks = storage.insert_on_tick[tick]
  for i, task in pairs(tasks) do
    if task.unit_number == unit_number then
      event.buffer.insert(task.items)
      tasks[i] = nil
      storage.pending_unit_tick[unit_number] = nil
      return
    end
  end
end

script.on_event(defines.events.on_player_mined_entity, mined, { { filter = "turret" } })
script.on_event(defines.events.on_robot_mined_entity, mined, { { filter = "turret" } })
