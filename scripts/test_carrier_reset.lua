-- Run with Lua 5.3 from the repository root.
server={getMapID=function() return 1 end, getAddonCount=function() return 0 end,
	getPlayers=function() return {} end, command=function() end}
property=setmetatable({}, {__index=function() return function() return 0 end end})
matrix={}
g_savedata={}
dofile('script.lua')

-- Keep the actual onCreate migration while replacing unrelated world operations.
ciwsThreatRestore=function() end
clearSupplies=function() end
clearFlags=function() end
generateIffFreqs=function() end
registerPopup=function() end
setSettingsToStandby=function() end
announce=function() end
resolveAirports=function() end

local function checkMigration(saved,expected)
	g_savedata=saved
	onCreate(false)
	assert(g_savedata.carrier_hp==expected)
	assert(g_savedata.carrier_hp_default_30000)
	return g_savedata
end
checkMigration({},30000)
checkMigration({carrier_hp=60000,carrier_hp_x60=true},30000)
checkMigration({carrier_hp=3000},30000)
checkMigration({carrier_hp=42000,carrier_hp_x60=true},42000)
local migrated=checkMigration({carrier_hp=60000,carrier_hp_x60=true},30000)
migrated.carrier_hp=60000
checkMigration(migrated,60000)
checkMigration({carrier_hp=3000,carrier_hp_x60=true},3000)

local reset={}
server.resetVehicleState=function(id) reset[id]=(reset[id] or 0)+1 end
server.setVehicleInvulnerable=function() end
setPopup=function() end
removeLoggedOutPlayers=function() end
sendWebMapBattleArea=function() end
g_savedata={carrier_hp=30000,aircraft_carrier={vehicle_ids={1,2,3},transforms={},
	flags={RED={vehicle_ids={4,5,6},transforms={},hp=30000,max_hp=30000},
		BLUE={vehicle_ids={7,8,9},transforms={},hp=0,max_hp=30000,destroyed=true,ciws_resume=true}}}}
g_savedata.aircraft_carrier.hp=20000
g_savedata.aircraft_carrier.max_hp=30000
g_in_game=true
finishGame(false)
for id=1,9 do assert(reset[id]==1, 'section was not reset: '..id) end
assert(getAircraftCarrierState('BLUE').hp==30000)
assert(getAircraftCarrierState('BLUE').ciws_enabled==true)
finishGame(true)
for id=1,9 do assert(reset[id]==1, 'idle finish reset a section again: '..id) end
print('carrier reset and migration OK')
