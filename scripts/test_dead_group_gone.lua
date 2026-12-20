-- Run with Lua 5.3 from the repository root. 消えた撃破グループの記録を捨てる条件の検査。
local now_ms=0
local groups,positions,components,vehicle_data={},{},{},{}
local failed_groups,failed_positions,failed_components={},{},{}
local despawned,despawned_groups,commands={}, {}, {}
local command_ticks,despawn_ticks,despawn_group_ticks={},{},{}
local despawn_groups_at_request={}
local events={}
local group_position_reads={}

server={
	getMapID=function() return 1 end,
	getAddonCount=function() return 0 end,
	getPlayers=function() return {} end,
	getTimeMillisec=function() return now_ms end,
	command=function(command)
		commands[#commands+1]=command
		command_ticks[#command_ticks+1]=g_game_tick_serial or 0
		events[#events+1]='command:'..command
	end,
	getVehicleGroup=function(group_id)
		if failed_groups[group_id] then return nil,false end
		return groups[group_id] or {},true
	end,
	getVehiclePos=function(vehicle_id)
		group_position_reads[vehicle_id]=(group_position_reads[vehicle_id] or 0)+1
		if failed_positions[vehicle_id] then return nil,false end
		return positions[vehicle_id],positions[vehicle_id]~=nil
	end,
	getVehicleComponents=function(vehicle_id)
		if failed_components[vehicle_id] then return nil,false end
		return components[vehicle_id],components[vehicle_id]~=nil
	end,
	getVehicleData=function(vehicle_id)
		return vehicle_data[vehicle_id],vehicle_data[vehicle_id]~=nil
	end,
	getPlayerPos=function() return nil,false end,
	setPlayerPos=function() end,
	despawnVehicle=function(vehicle_id)
		despawned[#despawned+1]=vehicle_id
		despawn_ticks[#despawn_ticks+1]=g_game_tick_serial or 0
		despawn_groups_at_request[#despawn_groups_at_request+1]=vehicle_data[vehicle_id] and vehicle_data[vehicle_id].group_id
		events[#events+1]='despawn:'..tostring(vehicle_id)
		return true
	end,
	despawnVehicleGroup=function(group_id)
		despawned_groups[#despawned_groups+1]=group_id
		despawn_group_ticks[#despawn_group_ticks+1]=g_game_tick_serial or 0
		events[#events+1]='despawn_group:'..tostring(group_id)
		return true
	end,
	spawnExplosion=function() end,
	setVehicleTooltip=function() end,
	setGroupPos=function() error('a dead group must not be moved') end,
}
property={
	slider=function(_,_,_,_,default) return default end,
	checkbox=function(_,default) return default end,
}
matrix={position=function(transform) return transform.x,transform.y,transform.z end}
g_savedata={}
dofile('script.lua')

announce=function() end
notify=function() end
setPopup=function() end
clearSupplies=function() end
clearFlags=function() end
generateIffFreqs=function() end
registerPopup=function() end
setSettingsToStandby=function() end
removeLoggedOutPlayers=function() end
sendWebMapBattleArea=function() end
resolveAirports=function() end

local function resetFixture()
	now_ms=0
	server.getAddonCount=function() return 0 end
	server.getAddonData=nil
	groups,positions,components,vehicle_data={},{},{},{}
	failed_groups,failed_positions,failed_components={},{},{}
	despawned,despawned_groups,commands={}, {}, {}
	command_ticks,despawn_ticks,despawn_group_ticks={}, {}, {}
	despawn_groups_at_request={}
	events={}
	group_position_reads={}
	server.despawnVehicle=function(vehicle_id)
		despawned[#despawned+1]=vehicle_id
		despawn_ticks[#despawn_ticks+1]=g_game_tick_serial or 0
		despawn_groups_at_request[#despawn_groups_at_request+1]=vehicle_data[vehicle_id] and vehicle_data[vehicle_id].group_id
		events[#events+1]='despawn:'..tostring(vehicle_id)
		return true
	end
	server.despawnVehicleGroup=function(group_id)
		despawned_groups[#despawned_groups+1]=group_id
		despawn_group_ticks[#despawn_group_ticks+1]=g_game_tick_serial or 0
		events[#events+1]='despawn_group:'..tostring(group_id)
		return true
	end
	g_savedata={
		gc_vehicle=true,missile_keep_sec=60,vehicle_hp=100,max_damage=1000,
		adaptive_hp=false,min_hp=1,hp_per_voxel=1,hp_step=0,vip_hp_multiplier=1,
		damage_popup=false,min_damage_popup=0,sunk_depth=0,auto_standby=false,
		auto_battle=false,aircraft_carrier={vehicle_ids={},transforms={}},
		ciws_contacts={},iff_vehicles={},iff_dynamic_vehicles={},
	}
	g_players={}
	g_vehicles={}
	g_vehicle_owners={}
	g_group_parents={}
	g_group_members={}
	g_group_parent_positions={}
	g_dead_groups={}
	g_explicit_despawn_vehicles={}
	g_explicit_despawn_groups={}
	g_pending_explicit_despawns={}
	g_pending_vehicle_despawns={}
	g_pending_vehicle_despawn_groups={}
	g_pending_link_requests={}
	g_webmap_restore_link_requests={}
	g_spawned_vehicle_by_steam={}
	g_spectator_cache_requests={}
	g_debug_vehicle_ids={}
	g_debug_vehicle_players={}
	g_ciws_contacts={}
	g_ciws_friend_index=nil
	g_ciws_friend_cache={}
	g_ciws_manual_hosts={}
	g_ciws_tracks={}
	g_ciws_position_cache={tick=-1,values={}}
	g_carrier_ciws_runtime={}
	g_iff_vehicles={}
	g_in_game=true
	g_in_countdown=false
	g_pause=false
	g_finish_dirty=false
	g_tick_count=0
	g_game_tick_serial=0
	g_player_status_dirty=false
	g_team_status_dirty=false
	g_has_webmap=true
	g_webmap_bindings={}
	g_pending_server_commands={}
	g_vip={team='OFF',steam_id=nil,defeated_teams={}}
end

local function addGroup(group_id,parent_id,ids)
	groups[group_id]={}
	g_group_members[tostring(group_id)]={}
	g_group_parents[tostring(group_id)]=parent_id
	g_savedata.group_parents=g_group_parents
	for _,id in ipairs(ids) do
		groups[group_id][#groups[group_id]+1]=id
		g_group_members[tostring(group_id)][tostring(id)]=true
		vehicle_data[id]={vehicle_id=id,group_id=group_id,name='Test vehicle'}
		components[id]={components={seats={}}}
		positions[id]={x=id==parent_id and 0 or 100,y=0,z=0}
		ciwsRememberContact(id,group_id)
	end
	positions[parent_id]={x=0,y=0,z=0}
end

local function addLinkedVehicle(vehicle_id,group_id,team,peer_id)
	local player={id=peer_id,name='Player '..peer_id,team=team,alive=true,ready=true,vehicle_id=vehicle_id,awaiting_vehicle=false}
	g_players[peer_id]=player
	local vehicle={
		vehicle_id=vehicle_id,group_id=group_id,alive=true,gc_time=60,player=player,
		hp=100,max_hp=100,damage_in_frame=0,damage_popup_time_team=0,damage_popup_time_other=0,
		damage_popup_value_team=0,damage_popup_value_other=0,component_data={voxels=10},ammo={},popup_ids={},
	}
	g_vehicles[#g_vehicles+1]=vehicle
	return player,vehicle
end

local function countMap(map)
	local count=0
	for _ in pairs(map or {}) do count=count+1 end
	return count
end

local function lastCommand(prefix)
	for i=#commands,1,-1 do
		if string.sub(commands[i],1,#prefix)==prefix then return commands[i] end
	end
end

local function eventIndex(prefix)
	for i,event in ipairs(events) do
		if string.sub(event,1,#prefix)==prefix then return i end
	end
end

local function finishRecord(group_id,parent_id)
	local record=beginDeadGroup(parent_id,'RED','hp_zero',group_id,parent_id)
	record.finish_pending=true
	return record
end

local function runTicks(from,count)
	for tick=from,from+count-1 do
		g_game_tick_serial=tick;now_ms=tick*17
		processPendingFinishedDeadGroups()
		processQueuedServerCommands()
	end
	return from+count
end

-- ゲーム側からグループが消えた（getVehicleGroup も getVehicleData も失敗）: 59 tick では残り、60 tick を超えたら捨てる。
resetFixture()
addGroup(500,500,{500,501})
local gone=finishRecord(500,500)
groups[500]=nil;failed_groups[500]=true
vehicle_data[500]=nil;vehicle_data[501]=nil
local tick=runTicks(1,59)
assert(g_dead_groups['500']==gone,'a group that failed for fewer than DEAD_GROUP_GONE_TICKS must be kept')
tick=runTicks(tick,3)
assert(g_dead_groups['500']==nil,'a group that stays unavailable with no known member must be dropped')
assert(g_savedata.dead_groups==nil or g_savedata.dead_groups['500']==nil,'the dropped record must also leave the saved data')

-- 途中で一度でも確認できたら、失敗の連続 tick 数は数え直す（40 + 回復 + 40 は 60 を超えても捨てない）。
resetFixture()
addGroup(510,510,{510,511})
local flaky=finishRecord(510,510)
groups[510]=nil;failed_groups[510]=true
vehicle_data[510]=nil;vehicle_data[511]=nil
tick=runTicks(1,40)
failed_groups[510]=nil;groups[510]={510}
vehicle_data[510]={vehicle_id=510,group_id=510}
tick=runTicks(tick,1)
assert(flaky.group_missing_ticks==nil,'a successful membership check must reset the failure counter')
groups[510]=nil;failed_groups[510]=true
vehicle_data[510]=nil
tick=runTicks(tick,40)
assert(g_dead_groups['510']==flaky,'failures separated by a successful check must not add up')

-- グループが確認できず、getVehicleData でも持ち主が確定できない車両（読み込み前など）が残る記録は、捨てずに残す。探索は間引く。
resetFixture()
addGroup(520,520,{520})
local unresolved=finishRecord(520,520)
groups[520]=nil;failed_groups[520]=true
vehicle_data[520]={vehicle_id=520} -- is_success は true だが group_id が無い
local data_reads=0
local get_vehicle_data=server.getVehicleData
server.getVehicleData=function(vehicle_id)
	data_reads=data_reads+1
	return get_vehicle_data(vehicle_id)
end
tick=runTicks(1,60)
local reads_before=data_reads
tick=runTicks(tick,150)
assert(g_dead_groups['520']==unresolved,'a record with an unresolved member must not be dropped')
assert(data_reads-reads_before<=5*4+4,'the fallback search for an unresolved record must be throttled (reads='..(data_reads-reads_before)..')')
server.getVehicleData=get_vehicle_data

-- スクリプトの読み込み直しでは、失敗の連続 tick 数を引き継がない。
resetFixture()
addGroup(530,530,{530})
local saved=finishRecord(530,530)
saved.group_missing_ticks=59
restoreDeadGroupRuntimeIndex()
assert(saved.group_missing_ticks==nil,'script reload must restart the failure counter')

-- 試合中（finish 前）の記録でも、グループが消えて覚えている車両も無ければ捨てる（updateDeadGroups の経路）。
resetFixture()
addGroup(540,540,{540})
local midgame=beginDeadGroup(540,'RED','hp_zero',540,540)
midgame.deadline_ms=0
groups[540]=nil;failed_groups[540]=true;vehicle_data[540]=nil
for t=1,120 do
	g_game_tick_serial=t;now_ms=t*17
	updateDeadGroups()
end
assert(g_dead_groups['540']==nil,'an expired in-game record whose group is gone must be dropped')

print('dead group gone, throttle, and reload checks: PASS')
