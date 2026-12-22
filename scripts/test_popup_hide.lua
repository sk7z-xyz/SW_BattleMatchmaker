-- Run with Lua 5.3 from the repository root. 味方のポップアップを隠す指定（チャットと WebMapOverlay）の検査。
local players={
	{id=1,name='me',steam_id='76561198000000001'},
	{id=2,name='mate',steam_id='76561198000000002'},
	{id=3,name='enemy',steam_id='76561198000000003'},
}
local shown={} -- [peer_id]=いま表示しているか
local messages={}
local next_id=0
server={
	getMapID=function() next_id=next_id+1 return next_id end,
	getAddonCount=function() return 0 end,
	getPlayers=function() return players end,
	getPlayerPos=function() return {x=0,y=0,z=0},true end,
	getVehiclePos=function() return {x=0,y=0,z=0},true end,
	setPopup=function(peer_id,_,_,is_show) shown[peer_id]=is_show end,
	removeMapID=function() end,
	setPopupScreen=function() end,
}
property={slider=function(_,_,_,_,default) return default end,checkbox=function(_,default) return default end}
matrix={position=function(t) return t.x,t.y,t.z end}
g_savedata={}
dofile('script.lua')
announce=function(text) messages[#messages+1]=text end
rememberGroupParentPosition=function() end
getParentID=function() return -1 end
calcPopupHeight=function() return 3 end
leave=function() end
despawnSupply=function() end
ciwsInvalidateFriendlies=function() end
g_savedata={max_damage=1000,min_damage_popup=0,damage_popup=true,damage_popup_distance=4500,sunk_depth=0}

g_players={[1]={name='me',team='RED'},[2]={name='mate',team='RED'},[3]={name='enemy',team='BLUE'}}
local vehicle={vehicle_id=10,group_id=10,alive=true,player=g_players[2],hp=50,max_hp=100,damage_in_frame=0,
	damage_popup_time_team=0,damage_popup_time_other=0,damage_popup_value_team=0,damage_popup_value_other=0,
	damage_popup_shake_h=0,damage_popup_shake_v=0,popup_ids={}}

local failures=0
local function check(name,ok)
	print((ok and 'ok: ' or 'FAILED: ')..name)
	if not ok then failures=failures+1 end
end
local function draw() updateVehicle(vehicle) return shown[1] end
local function event(sender,...) onCustomCommand('',sender,false,false,'?event','webmap_popup_hide',...) end
local function chat() onCustomCommand('',1,false,true,'?mm','ph') end
local ME,MATE='76561198000000001','76561198000000002'

g_game_tick_serial=100
check('shown at first',draw()==true)
event(1,ME,'1')
check('a player cannot send the event',draw()==true)
event(-1,ME,'2') event(-1,ME) event(-1) event(-1,'76561198000000009','1')
check('bad values and unknown players change nothing',draw()==true and next(g_overlay_popup_hide_until)==nil)

event(-1,ME,'1')
check('hidden by the overlay',draw()==false)
vehicle.damage_popup_time_other=60 vehicle.damage_popup_value_other=50
vehicle.damage_popup_time_team=60 vehicle.damage_popup_value_team=50
check('also while it takes damage',draw()==false and shown[3]==true)
vehicle.damage_popup_time_other=0 vehicle.damage_popup_time_team=0
vehicle.player=g_players[3] vehicle.damage_popup_time_other=60
check('enemy popups are not touched',draw()==true)
vehicle.player=g_players[1] vehicle.damage_popup_time_other=0
draw()
check('others still see me',shown[2]==true)
vehicle.player=g_players[2]
event(-1,ME,'0')
check('shown again',draw()==true)

event(-1,ME,'1')
g_game_tick_serial=g_game_tick_serial+1199
check('still hidden before the end',draw()==false)
event(-1,ME,'1')
g_game_tick_serial=g_game_tick_serial+1199
check('sending again keeps it hidden',draw()==false)
g_game_tick_serial=g_game_tick_serial+1
check('shown when the overlay goes silent',draw()==true)

event(-1,ME,'1') chat()
event(-1,ME,'0')
check('the chat setting stays when the overlay stops',draw()==false)
event(-1,ME,'1') chat()
check('the chat tells that the overlay still hides',draw()==false and messages[#messages]:find('WebMapOverlay')~=nil)
event(-1,ME,'0')
check('shown when neither hides',draw()==true)

event(-1,ME,'1')
onPlayerLeave(ME,'me',1,false,false)
check('leaving clears it',next(g_overlay_popup_hide_until)==nil)
print(failures==0 and 'RESULT: ok' or 'RESULT: failed')
os.exit(failures==0 and 0 or 1)
