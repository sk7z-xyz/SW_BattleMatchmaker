-- Run with Lua 5.3 from the repository root.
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

-- The integer setting accepts exactly the decided range and onCreate fills old saves.
local missile_setting=findSetting('missile_keep_sec')
assert(missile_setting and missile_setting.type=='integer' and missile_setting.min==0 and missile_setting.max==1200)
local _,valid_max=validateArg(missile_setting,'1200')
local _,invalid_max=validateArg(missile_setting,'1201')
local _,invalid_min=validateArg(missile_setting,'-1')
assert(valid_max and not invalid_max and not invalid_min)
assert(g_default_savedata.missile_keep_sec==60,'property default must expose 60 seconds')
resetFixture()
g_savedata={}
g_has_webmap=false
server.getAddonCount=function() return 1 end
server.getAddonData=function() return {name='WebMap'} end
onCreate(false)
assert(g_savedata.missile_keep_sec==60,'old saves must receive the 60 second default')
assert(lastCommand('?wm missile_keep_sec 60'),'WebMap must receive the default keep time after detection')
local set_command
for _,command in ipairs(g_commands) do if command.name=='set' then set_command=command;break end end
assert(set_command,'?mm set command must exist')
set_command.action(0,true,false,'missile_keep_sec','1200')
assert(g_savedata.missile_keep_sec==1200,'?mm set must accept the configured maximum')
assert(lastCommand('?wm missile_keep_sec 1200'),'setting changes must be sent to WebMap')
set_command.action(0,true,false,'missile_keep_sec','0')
assert(g_savedata.missile_keep_sec==0 and lastCommand('?wm missile_keep_sec 0'),
	'the zero keep time must be sent to WebMap as an integer')
set_command.action(0,true,false,'missile_keep_sec','1201')
assert(g_savedata.missile_keep_sec==0,'?mm set must reject values above the maximum')

resetFixture()
g_has_webmap=false
onCreate(false)
assert(not lastCommand('?wm missile_keep_sec '),'the setting command must be omitted when WebMap is absent')
set_command.action(0,true,false,'missile_keep_sec','60')
assert(not lastCommand('?wm missile_keep_sec '),'setting changes must not send a command without WebMap')

resetFixture()
addGroup(5,5,{5,6})
g_savedata.missile_keep_sec=0
local no_keep=beginDeadGroup(5,'RED','hp_zero',5,5)
assert(no_keep.deadline_ms==1000,'zero keep time must retain only the one-second cleanup window')
resetFixture()
addGroup(55,55,{55,56})
g_savedata.missile_keep_sec=60
local default_keep=beginDeadGroup(55,'RED','hp_zero',55,55)
assert(default_keep.deadline_ms==60000,'the default keep time must be sixty seconds')
resetFixture()
addGroup(6,6,{6,7})
g_savedata.missile_keep_sec=1200
local max_keep=beginDeadGroup(6,'BLUE','hp_zero',6,6)
assert(max_keep.deadline_ms==1200000,'the configured 1200 second maximum must be honored')

-- Raising the configured keep time extends maintained groups; lowering it keeps
-- their old deadlines while newly killed groups use the lower setting.
resetFixture()
addGroup(8,8,{8,9})
local raised_record=beginDeadGroup(8,'RED','hp_zero',8,8)
set_command.action(0,true,false,'missile_keep_sec','1200')
assert(raised_record.deadline_ms==1200000,'raising the keep time must extend an existing group from its death time')
set_command.action(0,true,false,'missile_keep_sec','30')
assert(raised_record.deadline_ms==1200000,'lowering the keep time must preserve an existing group deadline')
addGroup(9,90,{90,91})
local lowered_record=beginDeadGroup(90,'BLUE','hp_zero',9,90)
assert(lowered_record.deadline_ms==30000,'new groups must use the lowered setting')

-- Player death records a whole group once. At exactly 50m and with seats are near;
-- a seatless part just outside 50m is retained until the fixed deadline.
resetFixture()
addGroup(10,1,{1,2,3,4})
positions[2]={x=30,y=40,z=0}
positions[3]={x=0,y=50,z=1}
positions[4]={x=200,y=0,z=0}
components[4]={components={seats={[1]=true}}}
local player,root=addLinkedVehicle(1,10,'RED',1)
kill(1)
local record=g_dead_groups['10']
assert(record and record.team=='RED' and record.reason=='player_death')
assert(record.near_vehicle_ids['1'] and record.near_vehicle_ids['2'] and record.near_vehicle_ids['4'])
assert(record.far_vehicle_ids['3'] and not record.near_vehicle_ids['3'])
local fixed_deadline=record.deadline_ms
beginDeadGroup(1,'BLUE','duplicate event',10,1,player)
assert(g_dead_groups['10']==record and record.deadline_ms==fixed_deadline,'duplicate death must not extend the deadline')
now_ms=900;g_game_tick_serial=54;updateDeadGroups()
assert(not lastCommand('?wm cleanup_despawn '),'nearby IDs must not be announced before tick 55')
now_ms=916;g_game_tick_serial=55;updateDeadGroups()
assert(#despawned==0,'nearby deletion must not run when the notice is sent')
assert(lastCommand('?wm cleanup_despawn 1 2 4'),'nearby IDs must be announced five ticks before deletion')
now_ms=983;g_game_tick_serial=59;updateDeadGroups()
assert(#despawned==0,'nearby deletion must wait for all five notice ticks')
now_ms=1000;g_game_tick_serial=60;updateDeadGroups()
assert(countMap(record.requested_vehicle_ids)==3,'parent, exact-radius child and seated child must be deleted')
assert(not record.requested_vehicle_ids['3'],'far seatless child must be retained')
local near_command=lastCommand('?wm cleanup_despawn ')
assert(near_command and near_command:find('1',1,true) and near_command:find('2',1,true) and near_command:find('4',1,true))
assert(not near_command:find('3',1,true),'far child must not be announced as a planned deletion')
assert(eventIndex('command:?wm cleanup_despawn 1 2 4')<eventIndex('despawn:1'),
	'WebMap must be told about a planned individual deletion before the despawn call')
groups[10]={3}
now_ms=59917;g_game_tick_serial=3595;updateDeadGroups()
assert(despawned_groups[#despawned_groups]~=10,'expiry must be announced before the deadline')
assert(lastCommand('?wm cleanup_despawn 3'),'the last member must be announced five ticks before expiry')
now_ms=59983;g_game_tick_serial=3599;updateDeadGroups()
assert(despawned_groups[#despawned_groups]~=10,'expiry deletion must wait five notice ticks')
now_ms=60000;g_game_tick_serial=3600;updateDeadGroups()
assert(despawned_groups[#despawned_groups]==10,'expiry must remove the remaining group')
assert(lastCommand('?wm cleanup_despawn 3'),'expiry must identify the remaining vehicle before group deletion')
groups[10]={}
now_ms=60016;g_game_tick_serial=3601;updateDeadGroups()
assert(g_dead_groups['10']==nil,'confirmed empty group must release its death record')

-- If the game clock jumps past the deadline before a notice was sent, give the
-- group a fresh five-tick window from the first observed expiry.
resetFixture()
addGroup(12,12,{12,13})
local jumped_deadline=beginDeadGroup(12,'RED','hp_zero',12,12)
now_ms=60000;g_game_tick_serial=3600;updateDeadGroups()
assert(not jumped_deadline.group_delete_requested,'a tick jump past expiry must notify before deletion')
assert(lastCommand('?wm cleanup_despawn 12 13'),'a tick jump must still notify every current group member')
g_game_tick_serial=3604;now_ms=60066;updateDeadGroups()
assert(not jumped_deadline.group_delete_requested,'a tick jump must retain the full five-tick notice window')
g_game_tick_serial=3605;now_ms=60083;updateDeadGroups()
assert(despawned_groups[#despawned_groups]==12,'a tick-jumped expiry may delete after five ticks')

-- An ID that becomes classifiable as near after the initial notice receives its
-- own five ticks; an ID that left the group during the window is never deleted.
resetFixture()
addGroup(1300,1300,{1300,1301,1302})
positions[1301]={x=2,y=0,z=0};positions[1302]={x=2,y=0,z=0}
failed_components[1302]=true
local changed_membership=beginDeadGroup(1300,'RED','hp_zero',1300,1300)
g_game_tick_serial=55;now_ms=916;updateDeadGroups()
assert(changed_membership.cleanup_notice_ticks['1301'],'the known nearby member must be announced at tick 55')
groups[1300]={1300,1302}
vehicle_data[1301].group_id=999
failed_components[1302]=nil
g_game_tick_serial=58;now_ms=966;updateDeadGroups()
assert(not changed_membership.vehicle_ids['1301'],'a member that left the group must be dropped')
assert(changed_membership.cleanup_notice_ticks['1302'],'a newly classifiable target must be announced when it becomes known')
g_game_tick_serial=60;now_ms=1000;updateDeadGroups()
assert(not changed_membership.requested_vehicle_ids['1302'],'a new target must get its full five-tick window')
g_game_tick_serial=63;now_ms=1050;updateDeadGroups()
assert(changed_membership.requested_vehicle_ids['1302'],'the new target can be deleted after its notice window')

-- Natural disappearance after an expiry notice is observed without issuing a
-- redundant group or individual deletion.
resetFixture()
addGroup(14,14,{14,15})
local natural_expiry=beginDeadGroup(14,'BLUE','hp_zero',14,14)
now_ms=59917;g_game_tick_serial=3595;updateDeadGroups()
groups[14]={}
now_ms=59983;g_game_tick_serial=3599;updateDeadGroups()
assert(#despawned_groups==0 and #despawned==0,'a vehicle group that vanished naturally must not be deleted again')
assert(g_dead_groups['14']==nil,'a naturally empty group must release its record')

-- A failed group deletion falls back to individually deleting the same confirmed
-- members, using the notices that have already aged five ticks.
resetFixture()
addGroup(16,1600,{1600,1601,1602})
groups[16]={1601,1602}
local group_failure=beginDeadGroup(1600,'BLUE','hp_zero',16,1600)
local group_delete_attempts=0
server.despawnVehicleGroup=function(group_id)
	group_delete_attempts=group_delete_attempts+1
	events[#events+1]='despawn_group:'..tostring(group_id)
	return false
end
server.despawnVehicle=function(vehicle_id)
	despawned[#despawned+1]=vehicle_id
	events[#events+1]='despawn:'..tostring(vehicle_id)
	return true
end
now_ms=59917;g_game_tick_serial=3595;updateDeadGroups()
now_ms=60000;g_game_tick_serial=3600;updateDeadGroups()
assert(group_delete_attempts==1,'expiry must attempt a confirmed group deletion')
assert(#despawned==2,'a failed group deletion must fall back to individual confirmed IDs')
assert(eventIndex('command:?wm cleanup_despawn 1601 1602')<eventIndex('despawn_group:16'),
	'group deletion must follow the matured WebMap notice')
assert(group_failure.requested_vehicle_ids['1601'] and group_failure.requested_vehicle_ids['1602'],
	'fallback individual requests must be recorded for retry')

-- Parent coordinates move while the parent exists, but the death snapshot stays
-- fixed and is used after a parent-first despawn.
resetFixture()
addGroup(25,25,{25,26})
local fixed_position_record=beginDeadGroup(25,'RED','hp_zero',25,25)
positions[25]={x=500,y=0,z=0};positions[26]={x=510,y=0,z=0}
g_game_tick_serial=1;now_ms=16;updateDeadGroups()
assert(fixed_position_record.parent_position.x==0,'the death-time parent position must remain fixed')
groups[25]={26}
onVehicleDespawn(25,-1)
g_game_tick_serial=60;now_ms=1000;updateDeadGroups()
assert(fixed_position_record.far_vehicle_ids['26'] and not fixed_position_record.requested_vehicle_ids['26'],
	'a child must use the fixed death position when its parent has disappeared')

-- If the parent still exists at the near-cleanup tick, use its current position.
resetFixture()
addGroup(27,27,{27,28})
local live_position_record=beginDeadGroup(27,'BLUE','hp_zero',27,27)
positions[27]={x=500,y=0,z=0};positions[28]={x=510,y=0,z=0}
g_game_tick_serial=60;now_ms=1000;updateDeadGroups()
assert(live_position_record.near_vehicle_ids['28'],'a live parent position must be sampled at near cleanup')

-- HP-zero and sinking use the same entry point and record the parent before effects.
resetFixture()
addGroup(20,20,{20,21})
local _,hp_vehicle=addLinkedVehicle(20,20,'BLUE',2)
hp_vehicle.hp=1;hp_vehicle.damage_in_frame=1
updateVehicle(hp_vehicle)
assert(g_dead_groups['20'] and g_dead_groups['20'].reason=='hp_zero')
resetFixture()
addGroup(30,30,{30,31})
local _,sunk_vehicle=addLinkedVehicle(30,30,'RED',3)
g_savedata.sunk_depth=1
positions[30]={x=0,y=-2,z=0}
updateVehicle(sunk_vehicle)
assert(g_dead_groups['30'] and g_dead_groups['30'].reason=='sunk')

-- A separate live linked vehicle in the same group suspends deletion until it dies.
resetFixture()
addGroup(35,35,{35,36})
local dead_player,dead_root=addLinkedVehicle(35,35,'RED',35)
dead_player.alive=false;dead_player.vehicle_id=-1;dead_root.alive=false
local live_player=addLinkedVehicle(36,35,'RED',36)
beginDeadGroup(35,'RED','hp_zero',35,35,dead_player)
now_ms=60000;g_game_tick_serial=3600
updateDeadGroups()
assert(#despawned_groups==0,'a live linked vehicle must prevent group-wide deletion')
kill(36)
updateDeadGroups()
assert(#despawned_groups==0,'the last live link can end maintenance immediately while vehicle deletion waits')
now_ms=60083;g_game_tick_serial=3605;updateDeadGroups()
assert(despawned_groups[#despawned_groups]==35,'deletion must resume after the last live link is gone')

-- A parent despawn is recorded before unregistering its vehicle. A child-first
-- despawn leaves the parent mapping intact and does not create a death record.
resetFixture()
addGroup(40,40,{40,41})
local _,parent_vehicle=addLinkedVehicle(40,40,'RED',4)
groups[40]={41}
onVehicleDespawn(40,-1)
assert(g_dead_groups['40'] and g_dead_groups['40'].parent_id==40)
processPendingVehicleDespawns()
assert(g_group_parents['40']==40,'parent identity must survive while a group child remains')
resetFixture()
addGroup(50,50,{50,51})
onVehicleDespawn(51,-1)
assert(g_dead_groups['50']==nil,'a child despawn alone is not a group death')
processPendingVehicleDespawns()
assert(g_group_parents['50']==50,'child removal must not promote or clear the old parent')

-- Missing group/position/component APIs do not classify an unknown part as a missile.
-- Expiry falls back to confirmed IDs and request failures are retried without a second record.
resetFixture()
addGroup(57,57,{57,58})
failed_components[58]=true
positions[58]={x=1,y=0,z=0}
local unknown_seats_record=beginDeadGroup(57,'BLUE','hp_zero',57,57)
assert(unknown_seats_record.unresolved_vehicle_ids['58'],'near distance cannot override unknown seat occupancy')
g_game_tick_serial=60;now_ms=1000;updateDeadGroups()
assert(not unknown_seats_record.requested_vehicle_ids['58'],'a vehicle with unknown seats must not be deleted early')

resetFixture()
addGroup(60,60,{60,61})
failed_groups[60]=true;failed_positions[61]=true;failed_components[61]=true
local failed_record=beginDeadGroup(60,'BLUE','hp_zero',60,60)
assert(failed_record and failed_record.unresolved_vehicle_ids['61'])
g_game_tick_serial=60;now_ms=1000;updateDeadGroups()
assert(not failed_record.requested_vehicle_ids['61'],'unknown range and seats must remain unresolved')
server.despawnVehicle=function(id) despawned[#despawned+1]=id;return false end
g_game_tick_serial=72000;now_ms=1200000;updateDeadGroups()
assert(#despawned==0,'expiry notification must precede the first failed delete attempt')
updateDeadGroups()
assert(#despawned==0,'the first failed delete attempt must wait five ticks after notification')
g_game_tick_serial=72005;now_ms=1200083;updateDeadGroups()
local first_attempt=#despawned
assert(first_attempt>0,'expired API failure must attempt confirmed remaining IDs')
updateDeadGroups()
assert(#despawned==first_attempt,'a failed delete request must be throttled between retries')
g_game_tick_serial=72065;now_ms=1201083;updateDeadGroups()
assert(#despawned==first_attempt,'each retry must receive a fresh five-tick notification window')
g_game_tick_serial=72070;now_ms=1201166;updateDeadGroups()
assert(#despawned>first_attempt,'expired API failure must retry the known vehicle IDs')

-- gc_vehicle pauses all automatic sweeps; enabling it resumes against the original deadline.
resetFixture()
addGroup(70,70,{70,71})
beginDeadGroup(70,'RED','hp_zero',70,70)
g_savedata.gc_vehicle=false
now_ms=60000;g_game_tick_serial=4000;updateDeadGroups()
assert(#despawned_groups==0 and #despawned==0,'disabled GC must not issue automatic deletes')
g_savedata.gc_vehicle=true
updateDeadGroups()
assert(#despawned_groups==0,'re-enabled expired cleanup must notify before deleting')
now_ms=60083;g_game_tick_serial=4005;updateDeadGroups()
assert(despawned_groups[#despawned_groups]==70,'re-enabled GC must use the original deadline')

-- A group removal is marked explicit before callbacks, so it cannot create a death record.
resetFixture()
addGroup(80,80,{80,81})
plannedDespawnVehicleGroup(80,{80})
onVehicleDespawn(80,-1)
assert(g_dead_groups['80']==nil,'explicit ?mm remove must not start maintenance')
assert(lastCommand('?wm cleanup_despawn 80 81'),'group removal must identify all known group IDs first')
assert(not eventIndex('despawn_group:80'),
	'explicit group deletion must remain pending during the five-tick WebMap notice window')

-- IDs and groups are both reusable: an old record for group 130 must not block a
-- restored group with a different ID, even if it reuses an old vehicle ID.
resetFixture()
g_dead_groups['130']={group_id=130,parent_id=130,vehicle_ids={['130']=true,['131']=true}}
vehicle_data[130]={vehicle_id=130,group_id=132}
assert(not isDeadGroupVehicle(130,132),'an old vehicle ID in a new group must not inherit the old GC block')
groups[132]={130,132}
onVehicleSpawn(130,0,0,0,0,0,132)
assert(not g_dead_groups['130'].vehicle_ids['130'],'a new spawn must detach its reused ID from the old dead group')
onVehicleSpawn(132,0,0,0,0,0,132)
assert(not isDeadGroupVehicle(132,132),'a restored new group must not inherit another group GC record')

-- When the group listing API fails, saved IDs are only candidates: a vehicle
-- positively identified as belonging elsewhere must never receive a despawn.
resetFixture()
addGroup(135,135,{135,136})
vehicle_data[136].group_id=999
failed_groups[135]=true
local verified_record=beginDeadGroup(135,'RED','hp_zero',135,135)
g_game_tick_serial=55;now_ms=916;updateDeadGroups()
assert(not verified_record.requested_vehicle_ids['135'],'near cleanup must wait after its first notice')
g_game_tick_serial=60;now_ms=1000;updateDeadGroups()
assert(verified_record.requested_vehicle_ids['135'],'a data-confirmed member should still be cleaned')
assert(not verified_record.requested_vehicle_ids['136'],'a saved ID from another group must not be deleted')

-- A group ID reused while getVehicleGroup is unavailable is released only when
-- all previously recorded member IDs are confirmed absent or elsewhere.
resetFixture()
g_dead_groups['140']={group_id=140,parent_id=140,vehicle_ids={['140']=true,['141']=true}}
failed_groups[140]=true
assert(not reconcileDeadGroupReuse(140,142),'confirmed-absent members allow a new group lifecycle')
assert(g_dead_groups['140']==nil,'a reused group ID must release its old death record')

-- No restoration path may move, register, or claim an old dead group.
resetFixture()
addGroup(90,90,{90,91})
local dead={group_id=90,parent_id=90,team='RED',dead_at_ms=0,deadline_ms=60000,near_due_ms=1000,
	near_due_tick=60,vehicle_ids={['90']=true,['91']=true},near_vehicle_ids={['90']=true},
	far_vehicle_ids={['91']=true},unresolved_vehicle_ids={},requested_vehicle_ids={}}
g_dead_groups['90']=dead;g_savedata.dead_groups=g_dead_groups
g_group_parents['90']=90
local restore_player={id=9,name='restore',team='BLUE',alive=true,vehicle_id=-1,awaiting_vehicle=false}
g_players[9]=restore_player
assert(registerVehicle(90,restore_player)==nil,'registerVehicle must reject an old group')
assert(debugJoinVehicle(90)=='blocked','debug1 must reject an old group')
assert(tryLinkRestoredVehicle(90)==false,'WebMap restore must not relink an old group')
g_savedata.auto_link_on_spawn=true
g_player_steam_ids={[9]='steam-9'}
g_spawned_vehicle_by_steam['steam-9']={vehicle_id=90,name='Old group'}
assert(linkOwnedVehicleOnJoin(9)=='unavailable','auto-link must reject an old group')
onPlayerSit_(9,90,'Driver seat')
assert(#g_vehicles==0 and restore_player.vehicle_id==-1,'sitting must not register an old group')
onVehicleLoad(90)
assert(#g_vehicles==0,'load callbacks must not restore-link an old group')
orderSpectatorVehicle(9)
assert(restore_player.vehicle_id==-1,'spectator order must not claim an old group')
assert(ciwsCarrierFriendlyVehicles('RED',{})[91]==true,'same-team carrier CIWS must retain the dead group as friendly')
assert(ciwsCarrierFriendlyVehicles('BLUE',{})[91]~=true,'enemy carrier CIWS must not inherit dead-group friendship')
local manual_checks=0
local original_get_pos=server.getVehiclePos
server.getVehiclePos=function(id)
	if id==91 then manual_checks=manual_checks+1 end
	return original_get_pos(id)
end
g_ciws_contacts[500]={group_id=501}
g_ciws_manual_hosts[500]={team='RED'}
ciwsSelectThreat(500,{team='RED',radius=500,miss=100,speed=1},{auto_timer=3},0,0,0,10,{RED={}})
assert(manual_checks==0,'manual auto CIWS must skip same-team dead-group contacts')
server.getVehiclePos=original_get_pos

-- Last-player death ends the match immediately and cuts off missile maintenance;
-- leave by itself does not start a new death record.
resetFixture()
addGroup(100,100,{100,101})
local last_player,last_vehicle=addLinkedVehicle(100,100,'RED',10)
g_players[11]={id=11,name='Blue',team='BLUE',alive=true,ready=true,vehicle_id=101,awaiting_vehicle=false}
kill(10)
assert(g_dead_groups['100'],"last player's vehicle should enter the common record before finish processing")
assert(g_finish_dirty,'last player death must schedule the match-end check')
checkFinish()
-- 勝敗が決まっても FINISH_DELAY_TICKS 待ってから終了処理を行う。
assert(g_in_game and g_finish_due,'match end must wait FINISH_DELAY_TICKS before finishing')
g_game_tick_serial=g_game_tick_serial+FINISH_DELAY_TICKS
checkFinish()
assert(not g_in_game and g_dead_groups['100'] and g_dead_groups['100'].finish_pending,
	'last-player death must stop maintenance immediately and queue vehicle cleanup')
local finished_group_deletes=#despawned_groups
local finish_notice=eventIndex('command:?wm cleanup_despawn 100 101')
assert(finish_notice and not eventIndex('despawn_group:100'),'finish must notify first and defer vehicle deletion')
updateDeadGroups()
assert(#despawned_groups==finished_group_deletes,'finished matches must stop missile maintenance')
for tick=1,4 do
	g_game_tick_serial=tick;now_ms=tick*17
	processPendingFinishedDeadGroups()
	processQueuedServerCommands()
end
assert(#despawned_groups==finished_group_deletes,'finish cleanup must wait five ticks after notification')
g_game_tick_serial=5;now_ms=85
processPendingFinishedDeadGroups()
processQueuedServerCommands()
assert(despawned_groups[#despawned_groups]==100,'finish cleanup must delete after its five-tick window')
local finish_group_delete=eventIndex('despawn_group:100')
local finish_global_cleanup=eventIndex('command:?cleanup')
assert(finish_notice<finish_group_delete and finish_group_delete<finish_global_cleanup,
	'finish notifications and group deletion must precede the existing cleanup command')
groups[100]={}
processPendingFinishedDeadGroups()
assert(g_dead_groups['100']==nil,'confirmed finish cleanup must release the dead-group record')
resetFixture()
addGroup(110,110,{110,111})
local leaving=addLinkedVehicle(110,110,'RED',12)
leave(12)
assert(g_dead_groups['110']==nil,'leave alone must not begin a dead group')

-- Saved records and their original parent survive onCreate and are recovered on reload.
resetFixture()
local saved_record={group_id=120,parent_id=120,team='BLUE',dead_at_ms=0,deadline_ms=1000,near_due_ms=1000,
	near_due_tick=60,vehicle_ids={['120']=true,['121']=true},near_vehicle_ids={['120']=true},
	far_vehicle_ids={['121']=true},unresolved_vehicle_ids={},requested_vehicle_ids={}}
g_savedata={dead_groups={['120']=saved_record},group_parents={['120']=120},group_parent_positions={['120']={x=0,y=0,z=0}},
	ciws_contacts={},gc_vehicle=false,missile_keep_sec=60}
groups[120]={120,121};positions[120]={x=0,y=0,z=0}
onCreate(false)
assert(g_dead_groups['120']==saved_record and g_group_parents['120']==120,'reload must restore group GC metadata')
now_ms=1000;updateDeadGroups()
assert(#despawned_groups==0,'reload recovery must remain paused while gc_vehicle is false')
g_savedata.gc_vehicle=true;updateDeadGroups()
assert(#despawned_groups==0,'an expired saved group must be re-notified after reload')
g_game_tick_serial=5;now_ms=1083;updateDeadGroups()
assert(despawned_groups[#despawned_groups]==120,'reload recovery must collect an expired group when GC resumes')

-- A reload during a match resets g_in_game; restored dead groups must still be processed while waiting.
resetFixture()
g_in_game=false
g_dead_groups={}
assert(not shouldUpdateDeadGroups(),'no dead groups and no match: nothing to update')
g_dead_groups={['130']={group_id=130,vehicle_ids={}}}
assert(shouldUpdateDeadGroups(),'a restored dead group must be processed even when g_in_game is false after reload')
g_in_game=true;g_dead_groups={}
assert(shouldUpdateDeadGroups(),'during a match the update always runs')
assert(deadGroupKey(12)==deadGroupKey(12.0),'group id 12 and 12.0 must share a key')
assert(deadGroupKey(nil)==nil,'nil group id has no key')
g_in_game=false

-- The WebMap command is chunked to no more than twenty IDs per request.
resetFixture()
local many_ids={}
for id=1,45 do many_ids[#many_ids+1]=id end
notifyWebMapPlannedDespawn(many_ids)
assert(#commands==3)
for _,command in ipairs(commands) do
	local count=0
	for _ in string.gmatch(command,'%d+') do count=count+1 end
	assert(count<=20,'cleanup_despawn command exceeded twenty IDs')
end

-- Expiry notification of a real group still splits more than twenty IDs across
-- commands and waits the five ticks before the group API is called.
resetFixture()
local large_group_ids={}
for id=2000,2044 do large_group_ids[#large_group_ids+1]=id end
addGroup(2000,2000,large_group_ids)
beginDeadGroup(2000,'BLUE','hp_zero',2000,2000)
groups[2000]={}
for id=2001,2044 do groups[2000][#groups[2000]+1]=id end
now_ms=59917;g_game_tick_serial=3595;updateDeadGroups()
assert(#commands==3,'a forty-five vehicle group must be announced in three commands')
for _,command in ipairs(commands) do
	local count=0
	for _ in string.gmatch(command,'%d+') do count=count+1 end
	assert(count<=20,'expiry notification exceeded twenty IDs')
end
now_ms=60000;g_game_tick_serial=3600;updateDeadGroups()
assert(despawned_groups[#despawned_groups]==2000,'the large group must delete after its notice window')

local self_review_failures={}
local function runSelfReviewCase(name,fn)
	local ok,err=pcall(fn)
	if not ok then self_review_failures[#self_review_failures+1]=name..': '..tostring(err) end
end

-- Explicit removals notify WebMap first and issue the game deletion at least
-- five ticks later. The tick arrays are parallel to the command/delete histories.
runSelfReviewCase('explicit single-vehicle cleanup delay',function()
	resetFixture()
	addGroup(300,300,{300})
	g_game_tick_serial=10
	assert(plannedDespawnVehicle(300)==true,'a valid explicit delete must be accepted')
	assert(#despawned==0,'a WebMap cleanup notice must not delete the vehicle in the same tick')
	assert(lastCommand('?wm cleanup_despawn 300'),'single-vehicle cleanup must notify WebMap')
	for tick=11,14 do g_game_tick_serial=tick;processPendingExplicitDespawns() end
	assert(#despawned==0,'single-vehicle cleanup must wait all five ticks')
	g_game_tick_serial=15;processPendingExplicitDespawns()
	assert(#despawned==1 and despawned[1]==300,'single-vehicle cleanup must eventually delete its target')
	assert(despawn_ticks[1]-command_ticks[1]>=5,'the actual delete must be at least five ticks after notification')
end)

runSelfReviewCase('explicit group cleanup delay and all known IDs',function()
	resetFixture()
	addGroup(310,310,{310,311,312})
	g_game_tick_serial=20
	local accepted,ids=plannedDespawnVehicleGroup(310,{310})
	assert(accepted and #ids==3,'group cleanup must accept and capture every known member')
	assert(#despawned_groups==0,'group cleanup must not delete in the notification tick')
	assert(lastCommand('?wm cleanup_despawn 310 311 312'),'the group notice must include all known IDs')
	for tick=21,24 do g_game_tick_serial=tick;processPendingExplicitDespawns() end
	assert(#despawned_groups==0,'group cleanup must wait all five ticks')
	g_game_tick_serial=25;processPendingExplicitDespawns()
	assert(despawned_groups[1]==310,'group cleanup must eventually use the group API')
	assert(despawn_group_ticks[1]-command_ticks[1]>=5,'the group delete must be at least five ticks after notification')
end)

runSelfReviewCase('explicit group fallback and finish cleanup do not overlap',function()
	resetFixture()
	addGroup(313,313,{313,314})
	server.despawnVehicleGroup=function(group_id)
		despawned_groups[#despawned_groups+1]=group_id
		despawn_group_ticks[#despawn_group_ticks+1]=g_game_tick_serial or 0
		return false
	end
	g_game_tick_serial=40
	assert(plannedDespawnVehicleGroup(313,{313})==true,'the delayed group request must be accepted')
	g_game_tick_serial=45;processPendingExplicitDespawns()
	assert(#despawned_groups==1 and #despawned==2,'a failed group API must fall back to known individual IDs')
	for _,tick in ipairs(despawn_ticks) do
		assert(tick-command_ticks[1]>=5,'individual fallback deletes must honor the original notice window')
	end

	resetFixture()
	addGroup(315,315,{315,316})
	g_game_tick_serial=50
	plannedDespawnVehicleGroup(315,{315})
	local operation=g_explicit_despawn_groups['315']
	assert(operation and operation.pending,'the explicit group cleanup must be queued')
	cancelPendingExplicitDespawnsForFinish({315,316})
	assert(not operation.pending and #g_pending_explicit_despawns==0,
		'finish cleanup must take over a group already covered by its global delayed cleanup')
	g_game_tick_serial=55;processPendingExplicitDespawns()
	assert(#despawned_groups==0,'finish cleanup must not race a second direct group deletion')
end)

runSelfReviewCase('explicit cleanup coalesces repeats and survives natural disappearance or ID reuse',function()
	resetFixture()
	addGroup(320,320,{320})
	g_game_tick_serial=30
	assert(plannedDespawnVehicle(320)==true)
	assert(plannedDespawnVehicle(320)==true,'a duplicate target must reuse the pending operation')
	assert(#commands==1,'the same pending ID must not be notified twice')
	onVehicleDespawn(320,-1)
	groups[321]={320}
	vehicle_data[320]={vehicle_id=320,group_id=321,name='Reused vehicle'}
	ciwsRememberContact(320,321)
	g_game_tick_serial=32
	assert(plannedDespawnVehicle(320)==true,'the reused ID in a new group must be targetable')
	for tick=33,36 do g_game_tick_serial=tick;processPendingExplicitDespawns() end
	assert(#despawned==0,'a stale operation must not delete a naturally vanished vehicle or its replacement')
	g_game_tick_serial=37;processPendingExplicitDespawns()
	assert(#despawned==1 and despawn_groups_at_request[1]==321,
		'the new operation must delete the reused ID only from its newly confirmed group')
	assert(despawn_ticks[1]-command_ticks[2]>=5,'the replacement must wait five ticks after its own notice')

	resetFixture()
	g_has_webmap=false
	addGroup(322,322,{322})
	assert(plannedDespawnVehicle(322)==true and #despawned==1,
		'without WebMap, explicit deletion must retain its immediate behavior')
	assert(#commands==0,'without WebMap, explicit deletion must not send a notice')
	resetFixture()
	g_has_webmap=false
	addGroup(323,323,{323,324})
	assert(plannedDespawnVehicleGroup(323,{323})==true and #despawned_groups==1,
		'without WebMap, explicit group deletion must retain its immediate behavior')
	assert(#commands==0,'without WebMap, explicit group deletion must not send a notice')
	resetFixture()
	g_has_webmap=false
	addGroup(325,325,{325})
	server.despawnVehicle=function() return false end
	assert(plannedDespawnVehicle(325)==false and not g_explicit_despawn_vehicles['325'],
		'without WebMap, an immediate API failure must remain visible to callers')
end)

runSelfReviewCase('explicit single-vehicle API failures retry after a fresh notice window',function()
	resetFixture()
	addGroup(326,326,{326})
	local should_fail=true
	server.despawnVehicle=function(vehicle_id)
		despawned[#despawned+1]=vehicle_id
		despawn_ticks[#despawn_ticks+1]=g_game_tick_serial or 0
		if should_fail then return false end
		return true
	end
	g_game_tick_serial=60
	assert(plannedDespawnVehicle(326)==true,'the delayed request must report queue acceptance')
	g_game_tick_serial=65;processPendingExplicitDespawns()
	assert(#despawned==1 and g_explicit_despawn_vehicles['326'],
		'a failed delayed API must preserve the retry mark')
	assert(command_ticks[2]-despawn_ticks[1]==0,
		'a retry notice must be sent in the tick of the failed attempt')
	should_fail=false
	for tick=66,69 do g_game_tick_serial=tick;processPendingExplicitDespawns() end
	assert(#despawned==1,'the retry must also wait five ticks')
	g_game_tick_serial=70;processPendingExplicitDespawns()
	assert(#despawned==2 and despawn_ticks[2]-command_ticks[2]>=5,
		'a failed explicit deletion must retry after its renewed notice window')
end)

-- WebMap's history TTL tracks the largest active group retention. Removing the
-- final group sends the lower configured value immediately, without adding 30s.
runSelfReviewCase('WebMap keep time covers active groups and falls after removal',function()
	resetFixture()
	addGroup(330,330,{330,331})
	local record=beginDeadGroup(330,'RED','hp_zero',330,330)
	applyMissileKeepSetting(30)
	sendWebMapMissileKeepSec()
	assert(lastCommand('?wm missile_keep_sec 60'),
		'WebMap must keep the active group retention even after the setting is lowered')
	groups[330]={}
	now_ms=60000;g_game_tick_serial=3600;updateDeadGroups()
	assert(g_dead_groups['330']==nil,'the absent group must release its maintenance record')
	assert(lastCommand('?wm missile_keep_sec 30'),
		'WebMap must be sent the lower setting as soon as no group needs the old retention')
	assert(record.keep_sec==60,'the active group duration must remain the originally selected value')
end)

runSelfReviewCase('WebMap keep time is resent every 1800 ticks',function()
	resetFixture()
	g_has_webmap=true
	g_savedata.missile_keep_sec=90
	g_game_tick_serial=1799
	updateWebMapMissileKeepSync()
	assert(#commands==0,'the 1800-tick resend must not happen early')
	g_game_tick_serial=1800
	updateWebMapMissileKeepSync()
	assert(#commands==1 and commands[1]=='?wm missile_keep_sec 90','the latest value must be sent at tick 1800')
	g_game_tick_serial=3600
	updateWebMapMissileKeepSync()
	assert(#commands==2 and commands[2]=='?wm missile_keep_sec 90','an unchanged value must still be resent')
	g_has_webmap=false
	g_game_tick_serial=5400
	updateWebMapMissileKeepSync()
	assert(#commands==2,'the periodic resend must be silent without WebMap')
end)

runSelfReviewCase('dead-group absolute times rebase around a saved clock',function()
	resetFixture()
	local record={
		group_id=340,parent_id=340,dead_at_ms=10000,deadline_ms=60000,parent_position_at_ms=12000,
		near_due_tick=60,vehicle_ids={['340']=true},requested_vehicle_ids={['340']={at_ms=14500}},
	}
	g_savedata.dead_groups={['340']=record}
	g_savedata.group_parents={['340']=340}
	g_savedata.group_parent_positions={['340']={x=0,y=0,z=0,sampled_at_ms=13000}}
	g_dead_groups=g_savedata.dead_groups
	g_group_parents=g_savedata.group_parents
	g_group_parent_positions=g_savedata.group_parent_positions
	now_ms=15000
	checkpointDeadGroupClock()
	assert(g_savedata.dead_group_clock_ms==15000,'the latest server clock must be persisted')
	now_ms=5000 -- the clock restarted at a lower value after reload
	restoreDeadGroupRuntimeIndex()
	assert(record.deadline_ms-now_ms==45000 and record.deadline_ms-now_ms<=50000,
		'reload must preserve a nonnegative, bounded remaining deadline')
	assert(record.dead_at_ms==0 and record.parent_position_at_ms==2000,
		'death and parent-position timestamps must use the new clock basis')
	assert(record.requested_vehicle_ids['340'].at_ms==4500,
		'retry timestamps must also use the new clock basis')
	assert(g_savedata.group_parent_positions['340'].sampled_at_ms==3000,
		'saved parent samples must use the new clock basis')

	local expired={group_id=341,dead_at_ms=0,deadline_ms=10000,keep_sec=10,
		vehicle_ids={},near_due_tick=0}
	g_savedata.dead_groups={['341']=expired}
	g_dead_groups=g_savedata.dead_groups
	g_savedata.dead_group_clock_ms=20000
	now_ms=500
	restoreDeadGroupRuntimeIndex()
	assert(expired.deadline_ms==now_ms,'an already expired deadline must rebase to zero remaining time')

	server.getTimeMillisec=nil
	local tick_fallback={group_id=342,dead_at_ms=0,deadline_ms=1000,keep_sec=1,
		vehicle_ids={},near_due_tick=0}
	g_savedata.dead_groups={['342']=tick_fallback}
	g_dead_groups=g_savedata.dead_groups
	g_savedata.dead_group_clock_ms=20000
	restoreDeadGroupRuntimeIndex()
	assert(tick_fallback.deadline_ms==1000,'without the millisecond clock, tick-based timestamps must stay unchanged')
	server.getTimeMillisec=function() return now_ms end
end)

runSelfReviewCase('far group members keep their one-time classification until expiry',function()
	resetFixture()
	addGroup(350,350,{350,351})
	failed_positions[351]=true
	local record=beginDeadGroup(350,'RED','hp_zero',350,350)
	assert(record.unresolved_vehicle_ids['351'],'a failed provisional position lookup must remain unresolved')
	failed_positions[351]=nil
	positions[351]={x=200,y=0,z=0}
	g_game_tick_serial=55;now_ms=916;updateDeadGroups()
	assert(record.far_vehicle_ids['351'] and not record.near_vehicle_ids['351'],
		'the member must be classified as far at the first cleanup observation')
	positions[351]={x=30,y=0,z=0}
	g_game_tick_serial=60;now_ms=1000;updateDeadGroups()
	assert(record.far_vehicle_ids['351'] and not record.near_vehicle_ids['351'],
		'a far member must not be reclassified after approaching the dead parent')
	for _,command in ipairs(commands) do
		if command:match('^%?wm cleanup_despawn') then
			for id in command:gmatch('%d+') do assert(id~='351','a far member must not receive a near-cleanup notice') end
		end
	end
	for _,id in ipairs(despawned) do assert(id~=351,'a far member must not be deleted by near cleanup') end
	g_game_tick_serial=65;now_ms=1083;updateDeadGroups()
	for _,id in ipairs(despawned) do assert(id~=351,'a far member must remain until the retention deadline') end
	local function commandHasVehicleId(command,target)
		if not command:match('^%?wm cleanup_despawn') then return false end
		for id in command:gmatch('%d+') do if id==target then return true end end
		return false
	end
	for _,command in ipairs(commands) do
		assert(not commandHasVehicleId(command,'351'),'near cleanup must not notify the far member before expiry')
	end
	g_game_tick_serial=3595;now_ms=59917;updateDeadGroups()
	local final_notice_tick
	for index,command in ipairs(commands) do
		if commandHasVehicleId(command,'351') then final_notice_tick=command_ticks[index] end
	end
	assert(final_notice_tick==3595,'expiry cleanup must notify the far member in the final five-tick window')
	assert(despawned_groups[#despawned_groups]~=350,'expiry deletion must wait for the five-tick notice window')
	g_game_tick_serial=3600;now_ms=60000;updateDeadGroups()
	assert(despawned_groups[#despawned_groups]==350,'the far member must be collected when its retention deadline expires')
end)

runSelfReviewCase('finish keeps pending explicit deletion and clears absent targets',function()
	resetFixture()
	addGroup(360,360,{360,361})
	g_game_tick_serial=40
	assert(plannedDespawnVehicleGroup(360,{360})==true,'the explicit group deletion must be accepted')
	local operation=g_explicit_despawn_groups['360']
	local notice_tick=command_ticks[1]
	finishGame(false)
	assert(operation and operation.pending and g_pending_explicit_despawns[1]==operation,
		'finish must leave the accepted explicit deletion queued')
	assert(g_explicit_despawn_vehicles['360']==operation and g_explicit_despawn_vehicles['361']==operation,
		'finish must retain the target marks until callbacks or absence confirmation')
	for tick=41,44 do
		g_game_tick_serial=tick;processPendingExplicitDespawns();processQueuedServerCommands()
	end
	assert(#despawned_groups==0,'finish must not issue the group deletion before its notice window')
	g_game_tick_serial=45;processPendingExplicitDespawns();processQueuedServerCommands()
	assert(#despawned_groups==0,'finish must let the scheduled ?cleanup run before explicit fallback deletion')
	g_game_tick_serial=46;processPendingExplicitDespawns();processQueuedServerCommands()
	assert(#despawned_groups==1 and despawned_groups[1]==360,
		'the queued explicit group deletion must run after finish')
	assert(despawn_group_ticks[1]-notice_tick>=5,'finish must preserve the five-tick notice delay')
	processPendingExplicitDespawns()
	assert(#despawned_groups==1,'finish and the global cleanup path must not issue a second group deletion')

	resetFixture()
	addGroup(362,362,{362,363})
	g_game_tick_serial=50
	plannedDespawnVehicleGroup(362,{362})
	local externally_cleaned=g_explicit_despawn_groups['362']
	finishGame(false)
	groups[362]={}
	vehicle_data[362]=nil;vehicle_data[363]=nil
	g_game_tick_serial=55;processPendingExplicitDespawns()
	assert(#despawned_groups==0,'a group already removed by ?cleanup must not be deleted again')
	assert(not externally_cleaned.pending and g_explicit_despawn_groups['362']==nil,
		'an absent target must release its explicit deletion record')
	assert(g_explicit_despawn_vehicles['362']==nil and g_explicit_despawn_vehicles['363']==nil,
		'completion after finish must not leave explicit deletion marks behind')

	resetFixture()
	addGroup(364,364,{364,365})
	local dead_record=beginDeadGroup(364,'RED','hp_zero',364,364)
	g_game_tick_serial=70
	assert(plannedDespawnVehicleGroup(364,{364})==true)
	finishGame(false)
	for tick=71,74 do
		g_game_tick_serial=tick;processPendingExplicitDespawns();processPendingFinishedDeadGroups();processQueuedServerCommands()
	end
	g_game_tick_serial=75;processPendingExplicitDespawns();processPendingFinishedDeadGroups();processQueuedServerCommands()
	assert(#despawned_groups==0,'finish cleanup must not race the explicit group request')
	g_game_tick_serial=76;processPendingExplicitDespawns();processPendingFinishedDeadGroups()
	assert(#despawned_groups==1 and despawned_groups[1]==364,
		'the explicit operation must own the one group deletion while the dead-group finish record waits')
	processPendingFinishedDeadGroups()
	assert(#despawned_groups==1 and g_dead_groups['364']==dead_record,
		'the finish record must not issue a duplicate group deletion before despawn callbacks')
end)

runSelfReviewCase('group deletion retries when both membership APIs temporarily fail',function()
	resetFixture()
	addGroup(370,370,{370,371})
	local get_vehicle_data=server.getVehicleData
	server.getVehicleData=function() return nil,nil end
	failed_groups[370]=true
	g_game_tick_serial=10
	local accepted,ids=plannedDespawnVehicleGroup(370,{370})
	local operation=g_explicit_despawn_groups['370']
	assert(accepted and #ids==0,'the retryable request must retain its existing accepted-queue return meaning')
	assert(operation and operation.pending and g_pending_explicit_despawns[1]==operation,
		'an unconfirmed nonempty group must remain queued instead of appearing empty')
	assert(#despawned_groups==0 and #despawned==0,'an unconfirmed group must not be deleted')
	g_game_tick_serial=11;processPendingExplicitDespawns()
	assert(operation.pending,'a transient enumeration failure must retry on later ticks')
	failed_groups[370]=nil
	server.getVehicleData=get_vehicle_data
	g_game_tick_serial=12;processPendingExplicitDespawns()
	assert(lastCommand('?wm cleanup_despawn 370 371'),'recovered membership must be announced before deletion')
	for tick=13,16 do g_game_tick_serial=tick;processPendingExplicitDespawns() end
	assert(#despawned_groups==0,'recovered group deletion must still wait five ticks after notice')
	g_game_tick_serial=17;processPendingExplicitDespawns()
	assert(despawned_groups[1]==370,'recovered group membership must eventually be deleted')
	assert(despawn_group_ticks[1]-command_ticks[1]>=5,'retries must preserve the WebMap notice delay')
	assert(plannedDespawnVehicleGroup(nil,{})==false,'a request without a group key must not report acceptance')
end)

runSelfReviewCase('group membership retries stop at the configured bound',function()
	resetFixture()
	addGroup(380,380,{380,381})
	local get_vehicle_data=server.getVehicleData
	server.getVehicleData=function() return nil,nil end
	failed_groups[380]=true
	assert(plannedDespawnVehicleGroup(380,{380})==true,'the retryable group request must be accepted')
	local operation=g_explicit_despawn_groups['380']
	assert(operation and operation.pending,'the group-level retry must be queued')
	for tick=1,60 do g_game_tick_serial=tick;processPendingExplicitDespawns() end
	assert(not operation.pending and #g_pending_explicit_despawns==0,
		'a permanently unobservable group must stop retrying after the configured limit')
	assert(g_explicit_despawn_groups['380']==nil and g_explicit_despawn_vehicles['380']==nil,
		'a timed-out retry must release its group and vehicle marks')
	assert(#despawned_groups==0 and #despawned==0,'an unconfirmed group must never be deleted on timeout')
	server.getVehicleData=get_vehicle_data
end)

runSelfReviewCase('explicit cancellation releases all owned marks',function()
	resetFixture()
	addGroup(390,390,{390,391})
	assert(plannedDespawnVehicleGroup(390,{390})==true)
	local operation=g_explicit_despawn_groups['390']
	cancelPendingExplicitDespawnsForFinish({390,391})
	assert(operation and not operation.pending and #g_pending_explicit_despawns==0)
	assert(g_explicit_despawn_groups['390']==nil,'cancellation must release the group mark')
	assert(g_explicit_despawn_vehicles['390']==nil and g_explicit_despawn_vehicles['391']==nil,
		'cancellation must not leave vehicle marks without a pending deletion')
end)

assert(#self_review_failures==0,'self-review regressions failed:\n'..table.concat(self_review_failures,'\n'))

-- Stormworks の Lua 環境には pcall などが無い(実機で "attempt to call a nil value (global 'pcall')")。
-- 手元の Lua 5.3 は持っているので、テストでは通ってしまう。使ってはいけない関数を静的に検査する。
do
	local f=assert(io.open('script.lua','rb'))
	local source=f:read('a')
	f:close()
	local forbidden={'pcall','xpcall','string%.pack','string%.unpack','utf8%.','require%s*%(','io%.','os%.execute','os%.getenv','os%.remove','os%.rename'}
	for _,name in ipairs(forbidden) do
		local line_no=0
		for line in source:gmatch('[^\n]*') do
			line_no=line_no+1
			local code=line:gsub('%-%-.*$','')
			assert(not code:find(name),'script.lua:'..line_no..' uses '..name..', which is not available in the Stormworks Lua sandbox')
		end
	end
end
print('dead group GC, ownership, CIWS, and cleanup checks: PASS')
