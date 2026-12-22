-- Battle Matchmaker
-- Version 1.6.3

g_players={}
g_popups={}
-- ?mm popup_hide で味方車両のポップアップを隠しているプレイヤー: {[peer_id]=true}。本人の画面にだけ効く。
g_popup_hide_peers={}
-- WebMapOverlay が味方の印を出している間、同じポップアップを隠しているプレイヤー: {[peer_id]=隠すのをやめる g_game_tick_serial}。
-- Overlay は 5 秒ごとに送り直す。止まれば（異常終了・切断）、この tick で表示に戻る。
g_overlay_popup_hide_until={}
OVERLAY_POPUP_HIDE_TICKS=1200
g_destroy_popups={} -- 撃破表示: {pos,text,time,ids={[peer_id]=map_id}}
g_team_stats={}
g_vehicles={}
g_team_status_dirty=false
g_player_status_dirty=false
g_finish_dirty=false
g_in_game=false
g_in_countdown=false
g_pause=false
g_timer=0
g_remind_interval=3600
g_ui_reset_requested=false
g_flag_radius=1000
-- WebMapAddon
g_has_webmap=false
g_webmap_bindings={}
-- VIP はセッション単位で SteamID64 により管理する。保存データには保持しない。
g_vip={team='OFF',steam_id=nil,defeated_teams={}}
-- WebMap のリスポーンキャッシュ登録状態（Bridge と同様に Lua 再起動時に消える）
g_player_steam_ids={} -- {[peer_id]=steamid64}
g_webmap_cache_by_steam={} -- {[steamid64]={vehicle_name=string|nil, pending_vehicle_name=string|nil, pending_group_id=number|nil, restore_pending=boolean|nil}}
g_kill_log_tick=0 -- キルログの保留用の tick カウンタ（onTick で進める）
g_pending_kill_logs={} -- {{name=string, vehicle_id=number, due=number}} WebMap のキルログが来なければ Matchmaker のキルログを出す
g_recent_webmap_kills={} -- {[vehicle_id]=受信した tick} WebMap のキルログが先に届いた場合の照合用
KILL_LOG_WAIT_TICKS=60 -- WebMap のキルログを待つ時間（1 秒）
-- キルログの重複抑止: WebMap のキルログ（?event webmap_kill_log <vehicle_id>）が KILL_LOG_WAIT_TICKS 以内に届けば Matchmaker のキルログは出さない。
FINISH_DELAY_TICKS=60 -- 勝敗が決まってから終了処理を行うまでの待ち時間（1 秒）。WebMap のキルログなどが遅れて届くのを待つ
g_finish_due=nil -- 終了処理を行う g_game_tick_serial。nil なら勝敗は未確定
-- 試合ごとのキル数: WebMap のキルログ（?event webmap_kill_stat）から数え、試合終了の少し後に一覧を出す。
KILL_SUMMARY_DELAY_TICKS=120 -- 終了直前のキルログが WebMap から遅れて届くのを待つ（2 秒）
g_kill_counts={} -- {[エンコード済みの名前]={team=string, count=number}}
g_kill_summary_due=nil -- 一覧を出す g_game_tick_serial。nil なら予定なし
g_webmap_restore_link_requests={} -- {[parent_vehicle_id]={steam_id=string, peer_id=number|nil, retries=number}}
g_tick_count=0
g_game_tick_serial=0
g_cleanup_notice_ticks=5
g_cleanup_notice_ttl_ticks=600
g_explicit_despawn_retry_limit=60
g_freq_force_timer=0
g_ready_remind_timer=0
-- Ready 催促用ポップアップの表示先と移動状態。
-- StormWorks の PopupScreen 座標は画面中央が 0 の正規化座標として扱う。
g_ready_reminder_players={}
g_ready_popup_names={'are_you_ready'}
g_ready_popup_motion={
	are_you_ready={vx=0, vy=0},
}
g_ready_popup_collision_cooldowns={}
g_ready_popup_add_timer=0
g_ready_popup_max_count=8
-- 一時的な表示確認用。確認後は false に戻す。
g_debug_force_ready_reminder=false
g_pending_link_requests={} -- {[vehicle_id]=peer_id}
g_pending_vehicle_despawns={} -- {[vehicle_id]=true}
g_debug_vehicle_ids={} -- debug1 の対象車両。ロード完了時に BLUE として登録する。
g_debug_vehicle_players={} -- {[vehicle_id]=擬似プレイヤー}. g_players には混在させない。
g_pending_server_commands={} -- {{cmd=string, delay=number}, ...}
g_iff_vehicles={}
g_iff_freq={[1]=0,[2]=0,[3]=0}
g_group_parents={}  -- {[group_id]=parent_vehicle_id}
g_group_members={}  -- {[group_id]={[vehicle_id]=true}}
g_group_parent_positions={} -- {[group_id]={x=,y=,z=,tick=}}
g_dead_groups={} -- 保存済みの撃破グループ後処理
g_explicit_despawn_vehicles={} -- 明示削除のコールバックを撃破と誤認しないための印
g_explicit_despawn_groups={}
g_pending_explicit_despawns={} -- WebMap通知後の明示削除
g_pending_vehicle_despawn_groups={}
-- Airbase assignment state
g_flag_assignments = { RED = nil, BLUE = nil, CENTER = nil }
g_debug_flag_radii = {}
g_pending_center_flag_spawns = {}
g_altitude_scan_height = 750
g_battle_start_timer = 0
g_center_radius_last_update = -1
g_center_popup_ids = {}
g_center_info_popup_update_timer = 60
g_center_final_radius = 300
g_center_altitude_check_distance_limit = 6000
g_center_warning_distance = 75
g_boundary_warning_popup_ids = {}
g_center_popup_warning_distance = 75
g_auto_battle_state=nil -- {phase='wait_shuffle'|'wait_teleport', timer=ticks}
g_vehicle_owners={} -- {[vehicle_id]=peer_id}
-- チーム未参加（観戦者）の ?mm order 用。自分でスポーンした（または復元した）最新の親ビークルだけを記録する。
-- 着席では更新しないので、観戦中に乗った他人の車両は対象にならない。
g_spawned_vehicle_by_steam={} -- {[steamid64]={vehicle_id=parent_vehicle_id, name=string|nil}}
g_spectator_cache_requests={} -- {[parent_vehicle_id]=peer_id} onVehicleLoad で観戦者の車両を WebMap に登録するための保留
g_webmap_battle_area_last_signature=nil
g_webmap_battle_area_visible=false

-- WebMap のイベントまたは ?mm order が来る前に登録しておく。
function getPlayerSteamId(peer_id)
	local steam_id=g_player_steam_ids[peer_id]
	if steam_id then return steam_id end
	for _,player_info in pairs(server.getPlayers()) do
		if player_info.id==peer_id and player_info.steam_id then
			steam_id=tostring(player_info.steam_id)
			g_player_steam_ids[peer_id]=steam_id
			return steam_id
		end
	end
end

function getPlayerSteamIdFromPlayer(player)
	if not player then return nil end
	if player.steam_id and player.steam_id~='' then return tostring(player.steam_id) end
	return player.id and getPlayerSteamId(player.id) or nil
end

function isVipPlayer(player)
	return g_vip.team~='OFF'
		and g_vip.steam_id~=nil
		and player and player.team==g_vip.team
		and getPlayerSteamIdFromPlayer(player)==g_vip.steam_id
end

function findPeerIdBySteamId(steam_id)
	steam_id=tostring(steam_id)
	for peer_id,current_steam_id in pairs(g_player_steam_ids) do
		if current_steam_id==steam_id then return peer_id end
	end
	for _,player_info in pairs(server.getPlayers()) do
		if player_info.steam_id and tostring(player_info.steam_id)==steam_id then
			g_player_steam_ids[player_info.id]=steam_id
			return player_info.id
		end
	end
end

-- 通常の order と restore で、完全に同じ前方 8 m・上方 2 m の目標行列を使用する。
function getOrderTargetMatrix(peer_id)
	local position,is_success=server.getPlayerPos(peer_id)
	if not is_success then return nil end
	local look_x,_,look_z=server.getPlayerLookDirection(peer_id)
	local offset=matrix.translation(0, 2, -8)
	local rotation=matrix.rotationToFaceXZ(-look_x, -look_z)
	return matrix.multiply(position, matrix.multiply(rotation, offset))
end

function getMatrixHeading(transform)
	if not transform then return nil end
	-- sankou.lua の transform_to_attitude と同じ heading 定義（度数法）。
	local unlocked=math.abs(transform[10])<0.99999
	local yaw=unlocked and math.atan(-transform[9], transform[11]) or 0
	return 360-((yaw/(math.pi*2)+1)%1*360)
end

function requestWebMapVehicleCache(peer_id, vehicle)
	if not g_has_webmap then return end
	local steam_id=getPlayerSteamId(peer_id)
	if not steam_id then
		announce('WebMap cache registration skipped: SteamID64 not found.', peer_id)
		return
	end
	local cache_state=g_webmap_cache_by_steam[steam_id] or {}
	cache_state.pending_vehicle_name=vehicle.name
	cache_state.pending_group_id=vehicle.group_id
	g_webmap_cache_by_steam[steam_id]=cache_state
	server.command('?wm cache vehicle '..tostring(vehicle.vehicle_id)..' '..steam_id)
end

-- SGAC でチームに入っているプレイヤーの親ビークル(スポーン・?mm order による復元)の WeaponLink 確認を WebMap に頼む。
-- WebMap はリンク一覧が 0 件のときだけ全員に警告する。同じ車両には 1 回だけ頼む。
g_weapon_link_checked={} -- {[vehicle_id]=true}
function requestWebMapWeaponLinkCheck(peer_id, vehicle_id)
	if not g_has_webmap or g_savedata.game_mode_sjac~=false then return end
	local player=g_players[peer_id]
	if not player or g_weapon_link_checked[vehicle_id] then return end
	g_weapon_link_checked[vehicle_id]=true
	local owner_name=tostring(player.name or peer_id):gsub('%s','_')
	queueServerCommand('?wm weapon_link_check '..tostring(vehicle_id)..' '..owner_name,1)
end

function requestWebMapVehicleRestore(peer_id)
	if not g_has_webmap then return false end
	local steam_id=getPlayerSteamId(peer_id)
	if not steam_id then
		announce('WebMap restore skipped: SteamID64 not found.', peer_id)
		return false
	end
	-- Lua 再読み込み後はこのテーブルが空になるため、Bridge 側に残った古いキャッシュは使用しない。
	local cache_state=g_webmap_cache_by_steam[steam_id]
	if not cache_state or not cache_state.vehicle_name then
		announce('WebMap restore skipped: no cache registered in this script session.', peer_id)
		return false
	end
	if cache_state.restore_pending then return false,'pending' end

	local order_target=getOrderTargetMatrix(peer_id)
	if not order_target then return false end
	local sw_x,sw_y,sw_z=matrix.position(order_target)
	local heading=getMatrixHeading(order_target)
	if sw_x==nil or sw_y==nil or sw_z==nil or heading==nil then return false end

	-- WebMap: x=X、y=Z、z=Y（高度）。高度補正は加えない。
	cache_state.restore_pending=true
	server.command(string.format('?wm cache restore %s %.6f %.6f %.6f %.6f', steam_id, sw_x, sw_z, sw_y, heading))
	return true
end

function requestWebMapVehicleRestoreWithAnnounce(peer_id)
	local restore_requested,restore_reason=requestWebMapVehicleRestore(peer_id)
	if restore_requested then
		debugAnnounce('Vehicle restore requested.', peer_id)
	elseif restore_reason=='pending' then
		announce('Vehicle restore is already in progress.', peer_id)
	else
		announce('Vehicle not found.', peer_id)
	end
end

-- 1台の車両を持てるのは1人だけにする（復元時のスポーン通知で別の人に記録された場合も上書きする）。
function setSpawnedVehicleOwner(steam_id, vehicle_id, name)
	if not steam_id or not vehicle_id then return end
	for other_steam_id,record in pairs(g_spawned_vehicle_by_steam) do
		if record.vehicle_id==vehicle_id then
			g_spawned_vehicle_by_steam[other_steam_id]=nil
		end
	end
	g_spawned_vehicle_by_steam[steam_id]={vehicle_id=vehicle_id, name=name}
end

function forgetSpawnedVehicle(vehicle_id)
	for steam_id,record in pairs(g_spawned_vehicle_by_steam) do
		if record.vehicle_id==vehicle_id then
			g_spawned_vehicle_by_steam[steam_id]=nil
		end
	end
	g_spectator_cache_requests[vehicle_id]=nil
end

function getVehicleDisplayName(data)
	return (data and data.name and data.name~='') and data.name or 'Vehicle'
end

-- 観戦者（チーム未参加）が自分でスポーンした車両を、消したあと ?mm order で復元できるように WebMap へ登録する。
-- チーム参加者は従来どおり linkSpawnedVehicle 側で登録する。
function cacheSpectatorSpawnedVehicle(peer_id, vehicle_id)
	if not g_has_webmap then return end
	if g_players[peer_id] then return end
	local steam_id=getPlayerSteamId(peer_id)
	local record=steam_id and g_spawned_vehicle_by_steam[steam_id] or nil
	if not record or record.vehicle_id~=vehicle_id then return end
	local data,is_success=server.getVehicleData(vehicle_id)
	if not is_success or not data then return end
	record.name=getVehicleDisplayName(data)
	requestWebMapVehicleCache(peer_id, {vehicle_id=vehicle_id, group_id=data.group_id, name=record.name})
end

-- 現在も g_players に登録されている（ログアウト中を含む）プレイヤーか。
-- leave 後も vehicle.player に古いプレイヤーが残るため、それを「使用中」と誤判定しないために使う。
function isRegisteredPlayer(player)
	for _,registered_player in pairs(g_players) do
		if registered_player==player then return true end
	end
	return false
end

-- 自分以外の、現在も登録されているプレイヤーか。SteamID64 が同じなら本人とみなす（再接続で peer_id が変わるため）。
function isOtherRegisteredPlayer(player, peer_id, steam_id)
	if not player or player.id==peer_id then return false end
	if not isRegisteredPlayer(player) then return false end
	local player_steam_id=getPlayerSteamIdFromPlayer(player)
	if steam_id and player_steam_id==steam_id then return false end
	return true
end

-- 観戦者の車両グループを、他のプレイヤー（チーム参加者・debug1 の擬似プレイヤー・着席中の人）が使っていないか調べる。
function isVehicleGroupUsedByOtherPlayer(group_id, vehicle_id, peer_id)
	local steam_id=getPlayerSteamId(peer_id)
	local vehicle_ids={}
	local group_vehicle_ids,is_success=server.getVehicleGroup(group_id)
	if is_success and group_vehicle_ids then
		for _,id in ipairs(group_vehicle_ids) do vehicle_ids[#vehicle_ids+1]=id end
	end
	if #vehicle_ids==0 then vehicle_ids[1]=vehicle_id end

	for _,id in ipairs(vehicle_ids) do
		if g_debug_vehicle_ids[id] then return true end
		for _,player in pairs(g_players) do
			if player.vehicle_id==id and isOtherRegisteredPlayer(player, peer_id, steam_id) then return true end
		end
		local vehicle=findVehicle(id)
		if vehicle and isOtherRegisteredPlayer(vehicle.player, peer_id, steam_id) then return true end
		local component_data,components_ok=server.getVehicleComponents(id)
		if components_ok and component_data then
			for _,character_id in ipairs(component_data.characters or {}) do
				local seated_peer_id=findPeerIdByCharacterId(character_id)
				if seated_peer_id and seated_peer_id~=peer_id then return true end
			end
		end
	end
	return false
end

-- チーム未参加のプレイヤー用の ?mm order。自分でスポーン（または復元）した車両だけを対象にする。
function orderSpectatorVehicle(peer_id)
	local steam_id=getPlayerSteamId(peer_id)
	if not steam_id then
		announce('Cannot order: SteamID64 not found.', peer_id)
		return
	end

	local record=g_spawned_vehicle_by_steam[steam_id]
	local data,is_success
	if record then data,is_success=server.getVehicleData(record.vehicle_id) end
	if not record or not is_success or not data then
		if record then g_spawned_vehicle_by_steam[steam_id]=nil end
		requestWebMapVehicleRestoreWithAnnounce(peer_id)
		return
	end
	if isDeadGroupVehicle(record.vehicle_id,data.group_id) then
		announce('Cannot order: your vehicle group is being removed.', peer_id)
		return
	end

	if isVehicleGroupUsedByOtherPlayer(data.group_id, record.vehicle_id, peer_id) then
		announce('Cannot order: your vehicle is being used by another player.', peer_id)
		return
	end

	local order_target=getOrderTargetMatrix(peer_id)
	if not order_target then
		announce('Failed to get player position.', peer_id)
		return
	end
	server.setGroupPos(data.group_id, order_target)
	requestWebMapVehicleCache(peer_id, {
		vehicle_id=record.vehicle_id,
		group_id=data.group_id,
		name=record.name or getVehicleDisplayName(data),
	})
	debugAnnounce('Vehicle ordered.', peer_id)
end

-- チーム未参加のプレイヤー用の ?mm remove。order と同じく自分でスポーン（または復元）した車両だけを対象にする。
-- WebMap キャッシュは残すので、消したあとも ?mm order で復元できる。
function removeSpectatorVehicle(peer_id)
	local steam_id=getPlayerSteamId(peer_id)
	if not steam_id then
		announce('Cannot remove: SteamID64 not found.', peer_id)
		return
	end

	local record=g_spawned_vehicle_by_steam[steam_id]
	local data,is_success
	if record then data,is_success=server.getVehicleData(record.vehicle_id) end
	if not record or not is_success or not data then
		if record then g_spawned_vehicle_by_steam[steam_id]=nil end
		announce('Vehicle not found.', peer_id)
		return
	end

	if isVehicleGroupUsedByOtherPlayer(data.group_id, record.vehicle_id, peer_id) then
		announce('Cannot remove: your vehicle is being used by another player.', peer_id)
		return
	end

	plannedDespawnVehicleGroup(data.group_id,{record.vehicle_id})
	debugAnnounce('Your vehicle group has been removed.', peer_id)
end

function tryLinkRestoredVehicle(parent_vehicle_id)
	if isDeadGroupVehicle(parent_vehicle_id) then
		g_webmap_restore_link_requests[parent_vehicle_id]=nil
		return false
	end
	-- debug1 で明示的に割り当てた車両は、復元リンクで上書きしない。
	if g_debug_vehicle_ids[parent_vehicle_id] then
		g_webmap_restore_link_requests[parent_vehicle_id]=nil
		return false
	end
	local request=g_webmap_restore_link_requests[parent_vehicle_id]
	if not request then return false end

	local peer_id=request.peer_id or findPeerIdBySteamId(request.steam_id)
	if not peer_id then return false end
	request.peer_id=peer_id
	local player=g_players[peer_id]
	if not player then
		-- 観戦者（チーム未参加）の復元。試合管理には登録せず、所有者だけを記録する。
		-- 登録しないので onVehicleLoad を待つ必要はない。
		setSpawnedVehicleOwner(request.steam_id, parent_vehicle_id, request.vehicle_name)
		g_spectator_cache_requests[parent_vehicle_id]=nil
		g_vehicle_owners[parent_vehicle_id]=peer_id
		g_webmap_restore_link_requests[parent_vehicle_id]=nil
		debugAnnounce('Vehicle restored.', peer_id)
		return true
	end

	-- 親ビークルは必ず操作席を持つため、親ビークルだけを登録対象にする。
	-- onVehicleLoad 前はコンポーネントを取得できず登録に失敗するため、次の通知／tick で再試行する。
	local vehicle=registerVehicle(parent_vehicle_id, player)
	if vehicle then
		-- 一時 XML から復元した車両名ではなく、キャッシュ登録時の表示名を維持する。
		if request.vehicle_name and request.vehicle_name~='' then
			vehicle.name=request.vehicle_name
			vehicle.trimmed_name=trim(request.vehicle_name)
		end
		player.vehicle_id=parent_vehicle_id
		if vehicle.alive then player.awaiting_vehicle=false end
		g_vehicle_owners[parent_vehicle_id]=peer_id
		setSpawnedVehicleOwner(request.steam_id, parent_vehicle_id, vehicle.name)
		g_spectator_cache_requests[parent_vehicle_id]=nil
		if g_has_webmap then bindVehicleTeamToWebMap(parent_vehicle_id, player.team) end
		requestWebMapWeaponLinkCheck(peer_id, parent_vehicle_id)
		g_webmap_restore_link_requests[parent_vehicle_id]=nil
		g_player_status_dirty=true
		debugAnnounce('Vehicle restored.', peer_id)
		return true
	end
	return false
end

function linkRestoredVehicle(steam_id, parent_vehicle_id)
	if not parent_vehicle_id then return end
	local cache_state=g_webmap_cache_by_steam[steam_id]
	g_webmap_restore_link_requests[parent_vehicle_id]={
		steam_id=steam_id,
		peer_id=findPeerIdBySteamId(steam_id),
		vehicle_name=cache_state and cache_state.vehicle_name or nil,
		retries=600,
	}
	-- restore イベントが onVehicleLoad 後に届いた場合にも、この場で紐付けを試みる。
	tryLinkRestoredVehicle(parent_vehicle_id)
end

function updateWebMapRestoreLinks()
	for parent_vehicle_id,request in pairs(g_webmap_restore_link_requests) do
		if not tryLinkRestoredVehicle(parent_vehicle_id) then
			request.retries=request.retries-1
			if request.retries<=0 then
				g_webmap_restore_link_requests[parent_vehicle_id]=nil
			end
		end
	end
end

-- プレイヤーの撃破を知らせる。WebMap があり、撃破された車両が分かるときは、WebMap のキルログを少し待つ（重複を避ける）。
function requestKillLog(name, vehicle_id)
	local function show() notify('Kill Log', name..' is dead.', 9, -1) end
	if not g_has_webmap or not vehicle_id or vehicle_id<0 then
		show()
		return
	end
	local now=g_game_tick_serial or 0
	local received=g_recent_webmap_kills[vehicle_id]
	if received and now-received<=KILL_LOG_WAIT_TICKS then return end
	g_pending_kill_logs[#g_pending_kill_logs+1]={name=name, vehicle_id=vehicle_id, due=now+KILL_LOG_WAIT_TICKS}
end

-- WebMap のキルログの名前は空白を含められないので、?event で渡すときに空白を _ にしている。同じ変換で照合する。
function encodeKillStatName(name)
	return (tostring(name or ''):gsub('%s','_'))
end

function showKillSummary()
	local lines={}
	for encoded,entry in pairs(g_kill_counts) do
		if entry.count>0 then
			local display=encoded
			for _,player in pairs(g_players) do
				if encodeKillStatName(player.name)==encoded then display=tostring(player.name); break end
			end
			lines[#lines+1]={name=display,team=entry.team,count=entry.count,max_distance=entry.max_distance or 0}
		end
	end
	g_kill_counts={}
	if #lines==0 then return end
	table.sort(lines,function(a,b)
		if a.count~=b.count then return a.count>b.count end
		return a.name<b.name
	end)
	-- "[RED]  name  3kill" の形。ゲームのフォントは等幅ではないので、文字幅（getWidth）を測って空白で桁をそろえる。
	local gap_width=getWidth(string.byte(' '))*2
	local tag_width,name_width,kill_width=0,0,0
	for _,line in ipairs(lines) do
		line.tag='['..tostring(line.team)..']'
		line.kills=line.count..'kill'
		tag_width=math.max(tag_width,getTextWidth(line.tag))
		name_width=math.max(name_width,getTextWidth(line.name))
		kill_width=math.max(kill_width,getTextWidth(line.kills))
	end
	announce('===== Kills =====',-1)
	for _,line in ipairs(lines) do
		-- 最大キル距離（そのプレイヤーが取ったキルのうち、撃った車両と撃墜された車両がいちばん離れていたもの）。距離が分からなければ出さない。
		local longest=line.max_distance>0 and ('max '..string.format('%d',line.max_distance)..'m') or ''
		announce(padTextToWidth(line.tag,tag_width+gap_width)..padTextToWidth(line.name,name_width+gap_width)..padTextToWidth(line.kills,kill_width+gap_width)..longest,-1)
	end
end

function updatePendingKillLogs()
	local now=g_game_tick_serial or 0
	if g_kill_summary_due and now>=g_kill_summary_due then
		g_kill_summary_due=nil
		showKillSummary()
	end
	for vehicle_id,received in pairs(g_recent_webmap_kills) do
		if now-received>KILL_LOG_WAIT_TICKS*2 then g_recent_webmap_kills[vehicle_id]=nil end
	end
	if #g_pending_kill_logs==0 then return end
	local remaining={}
	for _,entry in ipairs(g_pending_kill_logs) do
		if entry.due<=now then
			notify('Kill Log', entry.name..' is dead.', 9, -1)
		else
			remaining[#remaining+1]=entry
		end
	end
	g_pending_kill_logs=remaining
end

-- 形式: ?event webmap_popup_hide <steam_id> <1: 隠す / 0: 隠すのをやめる>。アドオンからだけ受ける（プレイヤーが打っても何もしない）。
function handleOverlayPopupHide(sender_peer_id, steam_id, hidden)
	if sender_peer_id~=-1 or (hidden~='1' and hidden~='0') then return end
	local peer_id=steam_id and findPeerIdBySteamId(steam_id)
	if not peer_id then return end
	g_overlay_popup_hide_until[peer_id]=hidden=='1' and (g_game_tick_serial or 0)+OVERLAY_POPUP_HIDE_TICKS or nil
end

function isOverlayHidingPopups(peer_id)
	return (g_overlay_popup_hide_until[peer_id] or 0)>(g_game_tick_serial or 0)
end

function handleWebMapCacheEvent(event_name, ...)
	local args={...}
	if event_name=='webmap_kill_stat' then
		-- 形式: ?event webmap_kill_stat <killer_team> <killer_name> <victim_team> <victim_name> <distance_m>（名前の空白は _。距離がなければ 0）
		if not (g_in_game or g_kill_summary_due) then return end
		local killer_team,killer_name,victim_team,victim_name=args[1],args[2],args[3],args[4]
		if not killer_team or not killer_name or not victim_team or not victim_name then return end
		if killer_team==victim_team then return end -- 味方撃ちは数えない
		local entry=g_kill_counts[killer_name]
		if not entry then
			entry={team=killer_team,count=0,max_distance=0}
			g_kill_counts[killer_name]=entry
		end
		entry.count=entry.count+1
		-- 距離は整数 m。小数・負数・非数が来ても、表示の string.format('%d') で落ちないよう整数に丸める。
		local distance=tonumber(args[5]) or 0
		if distance~=distance or distance<0 then distance=0 end
		distance=math.floor(math.min(distance,1000000)+0.5)
		entry.max_distance=math.max(entry.max_distance or 0,distance)
		return
	end
	if event_name=='webmap_kill_log' then
		local vehicle_id=tonumber(args[1])
		if not vehicle_id then return end
		g_recent_webmap_kills[vehicle_id]=g_game_tick_serial or 0
		local remaining={}
		for _,entry in ipairs(g_pending_kill_logs) do
			if entry.vehicle_id~=vehicle_id then remaining[#remaining+1]=entry end
		end
		g_pending_kill_logs=remaining
		return
	end
	if event_name=='webmap_cache_restore' then
		local steam_id=args[1] and tostring(args[1]) or nil
		local parent_vehicle_id=tonumber(args[2])
		local cache_state=steam_id and g_webmap_cache_by_steam[steam_id] or nil
		if cache_state then cache_state.restore_pending=nil end
		if steam_id and parent_vehicle_id then linkRestoredVehicle(steam_id, parent_vehicle_id) end
		return
	end
	if event_name=='webmap_cache_restore_failed' then
		local steam_id=args[1] and tostring(args[1]) or nil
		if steam_id then
			g_webmap_cache_by_steam[steam_id]=nil
		end
		return
	end
	if event_name~='webmap_cache_register' then return end

	local status=args[1]
	local steam_id=args[2] and tostring(args[2]) or nil
	local group_id=tonumber(args[4])
	if not steam_id then return end
	local cache_state=g_webmap_cache_by_steam[steam_id]
	if not cache_state or not cache_state.pending_vehicle_name then return end
	if group_id and cache_state.pending_group_id~=group_id then return end
	if status=='success' then
		cache_state.vehicle_name=cache_state.pending_vehicle_name
		cache_state.pending_vehicle_name=nil
		cache_state.pending_group_id=nil
	elseif status=='failed' then
		cache_state.pending_vehicle_name=nil
		cache_state.pending_group_id=nil
		if not cache_state.vehicle_name then
			g_webmap_cache_by_steam[steam_id]=nil
		end
	end
end

-- WebMapへ渡すのは旗vehicleのIDと、CENTERの現在半径だけ。
-- 座標・tick・presetは通常vehicleの送信やWebMap表示では使用しない。
function webMapFlagPosition(flag_vehicle, radius_m)
	local vehicle_id=flag_vehicle and tonumber(flag_vehicle.vehicle_id) or nil
	if not vehicle_id then return 'null' end
	local radius_json=radius_m and (',"radius_m":'..tostring(math.floor(radius_m+0.5))) or ''
	return '{"vehicle_id":'..tostring(math.floor(vehicle_id))..radius_json..'}'
end

function getWebMapBattleAreaPayload()
	local flags=g_savedata.flag_vehicles or {}
	local hidden,seen,team_ids={},{},{RED={},BLUE={},PINK={},YELLOW={}}
	if g_savedata.aircraft_carrier then
		for owner,state in pairs(getAircraftCarrierStates()) do
			local team=owner~='MANUAL' and owner or state.ciws_team
			if team=='YLW' or team=='Standby' then team='YELLOW' end
			for _,id in ipairs(state.vehicle_ids or {}) do
				if type(id)=='number' and id>=0 and not seen[id] then
					seen[id]=true;hidden[#hidden+1]=id
					if team_ids[team] then team_ids[team][#team_ids[team]+1]=id end
				end
			end
		end
	end
	table.sort(hidden)
	local team_json={}
	for _,team in ipairs({'RED','BLUE','PINK','YELLOW'}) do
		table.sort(team_ids[team])
		team_json[#team_json+1]='"'..team..'":['..table.concat(team_ids[team],',')..']'
	end
	return '{"RED":'..webMapFlagPosition(flags.RED)..
		',"BLUE":'..webMapFlagPosition(flags.BLUE)..
		',"CENTER":'..webMapFlagPosition(flags.CENTER,getFlagMapRadius('CENTER'))..
		',"hidden_vehicle_ids":['..table.concat(hidden,',')..'],"carrier_teams":{'..table.concat(team_json,',')..'}}'
end

function sendWebMapBattleArea(force)
	if not g_has_webmap then return end
	local payload=getWebMapBattleAreaPayload()
	if #payload + 16 > 4000 then
		announce('WebMap battle_area payload exceeds 4000 characters.', -1)
		return
	end
	-- 通常送信は同一状態を抑制し、heartbeat/接続同期の force 送信は再送を許可する。
	if not force and g_webmap_battle_area_last_signature==payload then
		return
	end
	g_webmap_battle_area_last_signature=payload
	-- 旗操作中に積まれた古い battle_area は破棄し、最新の1件だけを送る。
	for i=#g_pending_server_commands,1,-1 do
		if string.sub(g_pending_server_commands[i].cmd,1,16)=='?wm battle_area ' then
			table.remove(g_pending_server_commands,i)
		end
	end
	queueServerCommand('?wm battle_area '..payload,1)
end

function sendWebMapMissileKeepSec()
	if not g_has_webmap then return end
	local keep_sec=clamp(tonumber(g_savedata.missile_keep_sec) or 60,0,1200)//1|0
	for _,record in pairs(g_dead_groups or {}) do
		if not record.finish_pending then
			local group_keep=tonumber(record.keep_sec)
			if group_keep==nil and type(record.deadline_ms)=='number' and type(record.dead_at_ms)=='number' then
				group_keep=math.max(0,math.floor((record.deadline_ms-record.dead_at_ms)/1000))
			end
			if group_keep==nil then group_keep=60 end
			group_keep=clamp(group_keep//1|0,0,1200)
			keep_sec=math.max(keep_sec,group_keep)
		end
	end
	server.command('?wm missile_keep_sec '..tostring(keep_sec))
end

function updateWebMapMissileKeepSync()
	if not g_has_webmap then return end
	local tick=g_game_tick_serial or 0
	if tick>0 and tick%1800==0 then sendWebMapMissileKeepSec() end
end

function checkpointDeadGroupClock()
	if not g_savedata then return nil end
	local now_ms
	if type(server.getTimeMillisec)=='function' then
		local ok,result=true,server.getTimeMillisec()
		if ok and type(result)=='number' and result==result and math.abs(result)~=math.huge then now_ms=result end
	end
	g_savedata.dead_group_clock_ms=now_ms
	return now_ms
end

function markWebMapBattleAreaVisibleIfComplete()
	if g_savedata.flag_vehicles.RED and g_savedata.flag_vehicles.BLUE then
		g_webmap_battle_area_visible=true
	end
end

-- finishGame now accepts an optional keep_airbase argument
-- airports: 複数の基地を設定できる構造化テーブル
-- 各エントリ: { tile = '<tile_name>', name = '<基地名>', x = <world_x>, y = <world_z> }
--0,0地点から50kmまでしか探索できないので、北極は無理です　それ以外ならOK
airports = {
	{ tile = 'mega_island_12_6', 			name = 'Oneill AirBase',   	    	x = 0, z = 0, y = 11 },
	{ tile = 'mega_island_2_6',     		name = 'Harrison AirBase',			x = 0, z = 0, y = 15},
	{ tile = 'island_15',					name = 'CoastGurd Outpost', 		x = 0, z = 0, y = 7},
	{ tile = 'island_34_military',			name = 'Military Base', 			x = 0, z = 0, y = 24},
	{ tile = 'island_33_tile_33',  			name = 'Donkk AirBase',         	x = -19100 , z = -4700, y = 10},
	{ tile = 'island_43_multiplayer_base',  name = 'Multiplayer Island Base',	x = 0, z = 0, y = 16},
	{ tile = 'arid_island_26_14',   		name = 'FJ Warner',          		x = 0, z = 0, y = 11 },
	{ tile = 'arid_island_19_11',   		name = 'Clarke Airfield',          	x = 0, z = 0, y = 21 },
	{ tile = 'arid_island_7_5',   			name = 'Ender Airfield',          	x = 0, z = 0, y = 177 },
}
ground_base = {
	{
		name = '1',
		points = {
			{ name = '1-1', x = 4000, z = -6000, y = 0 },
			{ name = '1-2', x = 1300, z = -3700, y = 0 },
		},
	},
	{
		name = '2',
		points = {
			{ name = '2-1', x = 1500, z = -8700, y = 0 },
			{ name = '2-2', x = 3000, z = -10600, y = 0 },
		},
	},
	{
		name = '3',
		points = {
			{ name = '3-1', x = 1100, z = -9400, y = 0 },
			{ name = '3-2', x = -200, z = -12000, y = 0 },
		},
	},
	{
		name = '4',
		points = {
			{ name = '4-1', x = -5700, z = -11000, y = 0 },
			{ name = '4-2', x = -8100, z = -12000, y = 0 },
		},
	},
	{
		name = '5',
		points = {
			{ name = '5-1', x = 1000, z = -6120, y = 0 },
			{ name = '5-2', x = -1300, z = -5500, y = 0 },
		},
	},
	-- 6 以降: Kashima のサーバーの SGAC で swap_flag された旗の位置の組(2026-09〜11 の試合ログから)。
	{
		name = '6',
		points = {
			{ name = '6-1', x = 1930, z = -33880, y = 0 },
			{ name = '6-2', x = -1940, z = -36370, y = 0 },
		},
	},
	{
		name = '7',
		points = {
			{ name = '7-1', x = -1050, z = -3570, y = 0 },
			{ name = '7-2', x = 4760, z = -5100, y = 0 },
		},
	},
	{
		name = '8',
		points = {
			{ name = '8-1', x = -6270, z = -26730, y = 0 },
			{ name = '8-2', x = -10510, z = -26250, y = 0 },
		},
	},
	{
		name = '9',
		points = {
			{ name = '9-1', x = -5040, z = -4070, y = 0 },
			{ name = '9-2', x = -6010, z = -7520, y = 0 },
		},
	},
	{
		name = '10',
		points = {
			{ name = '10-1', x = -8280, z = -29290, y = 0 },
			{ name = '10-2', x = -6770, z = -31440, y = 0 },
		},
	},
	{
		name = '11',
		points = {
			{ name = '11-1', x = -8060, z = -7080, y = 0 },
			{ name = '11-2', x = -7480, z = -5500, y = 0 },
		},
	},
	{
		name = '12',
		points = {
			{ name = '12-1', x = -4080, z = -35130, y = 0 },
			{ name = '12-2', x = -7160, z = -34830, y = 0 },
		},
	},
	{
		name = '13',
		points = {
			{ name = '13-1', x = 5280, z = -3610, y = 0 },
			{ name = '13-2', x = 3890, z = -6520, y = 0 },
		},
	},
	{
		name = '14',
		points = {
			{ name = '14-1', x = -2930, z = -6770, y = 0 },
			{ name = '14-2', x = -2020, z = -9320, y = 0 },
		},
	},
}

function generateIffFreqs()
	for i=1,3 do
		g_iff_freq[i]=math.random(10000,99999)*10+i
	end
	--server.announce('[IFF]','freq generated: '..g_iff_freq[1]..','..g_iff_freq[2]..','..g_iff_freq[3],-1)
end

g_ammo_supply_buttons={
	MG_K={42,50,'mg'},
	MG_AP={45,50,'mg'},
	MG_I={46,50,'mg'},

	LA_K={47,50,'la'},
	LA_HE={48,50,'la'},
	LA_F={49,50,'la'},
	LA_AP={50,50,'la'},
	LA_I={51,50,'la'},

	RA_K={52,25,'ra'},
	RA_HE={53,25,'ra'},
	RA_F={54,25,'ra'},
	RA_AP={55,25,'ra'},
	RA_I={56,25,'ra'},

	HA_K={57,10,'ha'},
	HA_HE={58,10,'ha'},
	HA_F={59,10,'ha'},
	HA_AP={60,10,'ha'},
	HA_I={61,10,'ha'},

	BS_K={62,1,'bs'},
	BS_HE={63,1,'bs'},
	BS_F={64,1,'bs'},
	BS_AP={65,1,'bs'},
	BS_I={66,1,'bs'},

	AS_HE={68,1,'as'},
	AS_F={66,1,'as'},
	AS_AP={70,1,'as'},
}

g_item_supply_buttons={
	['Take Extinguisher']	={1,10,0,  9},
	['Take Torch']			={1,27,0,400},
	['Take Welder']			={1,26,0,250},
	['Take FlashLight']		={2,15,0,100},
	['Take Binoculars']		={2, 6,0,  0},
	['Take NightVision']	={2,17,0,100},
	['Take Compass']		={2, 8,0,  0},
	['Take FirstAidKit']	={2,11,4,  0},
}

g_settings={}
g_setting_aliases={
	vip_hp_m='vip_hp_multiplier',
}
local function add_setting(name,key,type,min,max)
	table.insert(g_settings,{name=name,key=key,type=type,min=min,max=max})
end
add_setting('Vehicle HP','vehicle_hp','integer',1)
add_setting('VIP HP Multiplier','vip_hp_multiplier','number',0.1)
add_setting('Adaptive HP','adaptive_hp','boolean')
add_setting('Min HP','min_hp','integer',1)
add_setting('HP Per Voxel','hp_per_voxel','number',0)
add_setting('HP Step','hp_step','integer',0)
add_setting('Max Vehicle Damage','max_damage','integer',0)
add_setting('Carrier HP','carrier_hp','integer',1)
add_setting('Ammo supply Enabled','ammo_supply','boolean')
add_setting('MG Ammo Count','ammo_mg','integer',-1)
add_setting('LA Ammo Count','ammo_la','integer',-1)
add_setting('RA Ammo Count','ammo_ra','integer',-1)
add_setting('HA Ammo Count','ammo_ha','integer',-1)
add_setting('BS Ammo Count','ammo_bs','integer',-1)
add_setting('AS Ammo Count','ammo_as','integer',-1)
add_setting('Game Time (min)','game_time','number',1)
add_setting('Order Command Enabled (in battle)','order_enabled','boolean')
add_setting('TPS Enabled (in battle)','tps_enabled','boolean')
add_setting('Nameplate Enabled (in battle)','nameplate_enabled','boolean')
add_setting('Debug Log (vehicle operation messages)','debug_log','boolean')
add_setting('Player Damage (in battle)','player_damage','boolean')
add_setting('Show Friends on map','show_friends','boolean')
add_setting('Auto standby','auto_standby','boolean')
add_setting('Auto battle after finish','auto_battle','boolean')
add_setting('Auto vehicle cleanup','gc_vehicle','boolean')
add_setting('Missile keep time (sec)','missile_keep_sec','integer',0,1200)
add_setting('Auto auth','auto_auth','boolean')
add_setting('Sunk Depth','sunk_depth','integer',0)
add_setting('Auto Link on Spawn','auto_link_on_spawn','boolean')
add_setting('Damage Popup','damage_popup','boolean')
add_setting('Min Damage Popup','min_damage_popup','integer',0)
add_setting('Damage Popup Max Height','damage_popup_max_height','integer',0)
add_setting('Damage Popup Distance','damage_popup_distance','integer',0)
add_setting('Auto Admin','auto_admin','boolean')
add_setting('Game Mode SJAC','game_mode_sjac','boolean')
add_setting('Battle Mode','battle_mode','integer',0,1)
add_setting('Player Status Display','player_status','integer',0,1)

g_default_teams={
	'RED',
	'BLUE',
	'PINK',
	'YLW',
}

g_temporary_team='Standby'

g_default_savedata={
	vehicle_hp			=property.slider("Vehicle HP", 50, 7000, 10, 50),
	vip_hp_multiplier	=1,
	adaptive_hp			=property.checkbox("Adaptive HP Enabled", false),
	min_hp				=property.slider("Min HP", 50, 7000, 10, 2000),
	hp_per_voxel		=property.slider("HP Per Voxel", 0, 10, 0.1, 4),
	hp_step				=property.slider("HP Step", 10, 1000, 10, 500),
	max_damage			=1000,
	carrier_hp			=30000,
	ammo_supply			=property.checkbox("Ammo supply Enabled", true),
	ammo_mg				=-1,
	ammo_la				=-1,
	ammo_ra				=-1,
	ammo_ha				=-1,
	ammo_bs				=-1,
	ammo_as				=-1,
	game_time			=property.slider("Game time (min)", 1, 60, 1, 15),
	order_enabled		=property.checkbox("Order Command Enabled (in battle)", true),
	tps_enabled			=property.checkbox("Third Person Enabled (in battle)", true),
	nameplate_enabled	=property.checkbox("Nameplate Enabled (in battle)", true),
	debug_log			=property.checkbox("Debug Log (vehicle operation messages)", false),
	player_damage		=property.checkbox("Player Damage Enabled (in battle)", false),
	show_friends		=property.checkbox("Show Friends on map", true),
	auto_standby		=property.checkbox("Auto Standby after battle", true),
	auto_battle			=property.checkbox("Auto battle after finish", false),
	gc_vehicle			=property.checkbox("Auto vehicle cleanup", true),
	missile_keep_sec	=property.slider("Missile keep time (sec)", 0, 1200, 1, 60),
	supply_vehicles		={},
	flag_vehicles		={},
	auto_auth			=property.checkbox("Auto Auth", true),
	sunk_depth			=property.slider("Sunk Depth", -100, 200, 1, 1),
	iff_vehicles		={},
	iff_dynamic_vehicles	={},	-- 旗(空母)に合わせて自動配置した IFF: {{vehicle_id=, x=, y=, z=}, ...}
	iff_fixed_auto_removed	=false,	-- 両旗が北極にあるため固定 IFF を自動で消したか
	aircraft_carrier	={vehicle_ids={}, transforms={}},
	auto_link_on_spawn	=true,
	shuffle_history		={},
	shuffle_history_K	=4,
	damage_popup		=property.checkbox("Damage Popup", true),
	min_damage_popup	=property.slider("Min Damage Popup", 0, 100, 5, 30),
	damage_popup_max_height = property.slider("Damage Popup Max Height", 0, 150, 10, 15),
	damage_popup_distance = property.slider("Damage Popup Distance", 0, 20000, 100, 4500),
	auto_admin		=property.checkbox("Auto admin", false),
	game_mode_sjac		=property.checkbox("Game Mode SJAC:True SGAC:False", true),
	battle_mode			=0,
	player_status		=0,

}

local function normalizeTeamName(team_name)
	if team_name == 'r' or team_name == 'R' or team_name == 'red' then
		return 'RED'
	elseif team_name == 'b' or team_name == 'B' or team_name == 'blue' then
		return 'BLUE'
	end
	if team_name then
		return string.upper(team_name)
	end
	return g_temporary_team
end

local function execTargeted(peer_id, is_admin, target_peer_id, fn)
	if not checkTargetPeerId(target_peer_id, peer_id, is_admin) then return end
	fn(target_peer_id or peer_id)
end

g_mag_names={}
for i=1,10 do g_mag_names[i]='magazine_'..tostring(i) end

-- Shuffle2 constants (: K=4, max_same ratio=0.4)
local SHUFFLE_HISTORY_K = 4
local MAX_SAME_RATIO = 0.4
local SHUFFLE_VIOLATION_WEIGHT = 10000 -- JS
local SHUFFLE_PROFILE_KEY = string.format('%d%d', (7919 * 96680) + 3060, (7879 * 3130) + 5405)

-- Use SteamID64 for persisted shuffle history so reconnecting players keep their history.
local function get_shuffle_history_player_key(peer_id)
	local steam_id = getPlayerSteamId(peer_id)
	if steam_id and steam_id ~= '' then return tostring(steam_id) end
	return 'peer:'..tostring(peer_id)
end

local function shuffle_pair_key(player_a, player_b)
	player_a = tostring(player_a)
	player_b = tostring(player_b)
	if player_a > player_b then player_a, player_b = player_b, player_a end
	return player_a..'-'..player_b
end

local function matches_shuffle_profile(player_key)
	player_key = tostring(player_key or '')
	if #player_key ~= #SHUFFLE_PROFILE_KEY or not player_key:match('^%d+$') then return false end
	for i=1,#player_key do
		local difference = player_key:byte(i) - SHUFFLE_PROFILE_KEY:byte(i)
		if difference ~= 0 then return difference < 0 end
	end
	return false
end

--  (g_savedata.shuffle_history)  pairCounts
local function build_pair_counts()
	local counts = {}
	local history = g_savedata.shuffle_history
	if not history then return counts end
	local limit = SHUFFLE_HISTORY_K
	for i = 1, math.min(#history, limit) do
		local round = history[i]
		if round then
			local teams = {}
			for pid, team in pairs(round) do
				teams[team] = teams[team] or {}
				table.insert(teams[team], pid)
			end
			for _, members in pairs(teams) do
				for a=1,#members-1 do
					for b=a+1,#members do
						local key = shuffle_pair_key(members[a], members[b])
						counts[key] = (counts[key] or 0) + 1
					end
				end
			end
		end
	end
	return counts
end

local function pair_penalty_for_set(members, pairCounts, playerKeys)
	if not pairCounts then return 0 end
	playerKeys = playerKeys or {}
	local penalty = 0
	for i=1,#members-1 do
		for j=i+1,#members do
			local player_a = playerKeys[members[i]] or get_shuffle_history_player_key(members[i])
			local player_b = playerKeys[members[j]] or get_shuffle_history_player_key(members[j])
			local key = shuffle_pair_key(player_a, player_b)
			penalty = penalty + (pairCounts[key] or 0)
		end
	end
	return penalty
end

local function heuristic_assign(peer_list, prev_map, pairCounts, teamSizes, teamNames, attempts, playerKeys, fixedTeams)
	attempts = attempts or 12
	playerKeys = playerKeys or {}
	fixedTeams = fixedTeams or {}
	local n = #peer_list
	if n == 0 then return nil end
	-- precompute maxSame per team
	local maxSame = {}
	for i=1,#teamSizes do maxSame[i] = math.min(teamSizes[i], math.ceil(MAX_SAME_RATIO * teamSizes[i])) end
	local function history_key(pid)
		return playerKeys[pid] or get_shuffle_history_player_key(pid)
	end

	local function calc_pair_inc(pid, members)
		local s = 0
		for _, m in ipairs(members) do
			local key = shuffle_pair_key(history_key(pid), history_key(m))
			s = s + (pairCounts[key] or 0)
		end
		return s
	end

	local function score_assignment(teams)
		local pair = 0
		local violation = 0
		for t=1,#teams do
			pair = pair + pair_penalty_for_set(teams[t], pairCounts, playerKeys)
			if prev_map then
				local same = 0
				for _, pid in ipairs(teams[t]) do if prev_map[history_key(pid)] == teamNames[t] then same = same + 1 end end
				if same > maxSame[t] then violation = violation + (same - maxSame[t]) end
			end
		end
		local score = violation * SHUFFLE_VIOLATION_WEIGHT + pair
		return score, pair, violation
	end

	local function make_initial_assignment(order)
		local teams = {}
		local sameCounts = {}
		for i=1,#teamSizes do teams[i] = {}; sameCounts[i] = 0 end
		-- Place constrained players first so their assigned team always retains a slot.
		for _, pid in ipairs(order) do
			local fixedTeam = fixedTeams[pid]
			if fixedTeam then
				if not teamSizes[fixedTeam] or #teams[fixedTeam] >= teamSizes[fixedTeam] then return nil end
				table.insert(teams[fixedTeam], pid)
				if prev_map and prev_map[history_key(pid)] == teamNames[fixedTeam] then
					sameCounts[fixedTeam] = sameCounts[fixedTeam] + 1
				end
			end
		end
		for _, pid in ipairs(order) do
			if not fixedTeams[pid] then
				local bestT, bestCost = nil, math.huge
				for t=1,#teamSizes do
					if #teams[t] < teamSizes[t] then
						local inc = calc_pair_inc(pid, teams[t])
						local newSame = sameCounts[t] + (prev_map and prev_map[history_key(pid)] == teamNames[t] and 1 or 0)
						local viol = 0
						if newSame > maxSame[t] then viol = newSame - maxSame[t] end
						local cost = inc + viol * SHUFFLE_VIOLATION_WEIGHT + math.random() * 1e-6
						if cost < bestCost then bestCost = cost; bestT = t end
					end
				end
				if not bestT then bestT = 1 end
				table.insert(teams[bestT], pid)
				if prev_map and prev_map[history_key(pid)] == teamNames[bestT] then sameCounts[bestT] = sameCounts[bestT] + 1 end
			end
		end
		return teams
	end

	local function local_search(teams, maxIter)
		local bestScore, bestPair, bestViol = score_assignment(teams)
		for iter=1,maxIter do
			-- random swap between different teams
			local t1 = math.random(1,#teams)
			local t2 = math.random(1,#teams)
			if t1 == t2 or #teams[t1] == 0 or #teams[t2] == 0 then goto cont end
			local i1 = math.random(1,#teams[t1])
			local i2 = math.random(1,#teams[t2])
			local p1 = teams[t1][i1]
			local p2 = teams[t2][i2]
			if fixedTeams[p1] or fixedTeams[p2] then goto cont end

			-- compute delta pair penalty
			local old_pair = 0
			for _, m in ipairs(teams[t1]) do if m ~= p1 then old_pair = old_pair + (pairCounts[shuffle_pair_key(history_key(p1), history_key(m))] or 0) end end
			for _, m in ipairs(teams[t2]) do if m ~= p2 then old_pair = old_pair + (pairCounts[shuffle_pair_key(history_key(p2), history_key(m))] or 0) end end

			local new_pair = 0
			for _, m in ipairs(teams[t1]) do if m ~= p1 then new_pair = new_pair + (pairCounts[shuffle_pair_key(history_key(p2), history_key(m))] or 0) end end
			for _, m in ipairs(teams[t2]) do if m ~= p2 then new_pair = new_pair + (pairCounts[shuffle_pair_key(history_key(p1), history_key(m))] or 0) end end

			local deltaPair = new_pair - old_pair

			-- compute violation delta
			local violDelta = 0
			if prev_map then
				local oldSame1 = 0; for _,m in ipairs(teams[t1]) do if m ~= p1 and prev_map[history_key(m)] == teamNames[t1] then oldSame1 = oldSame1 + 1 end end
				local oldSame2 = 0; for _,m in ipairs(teams[t2]) do if m ~= p2 and prev_map[history_key(m)] == teamNames[t2] then oldSame2 = oldSame2 + 1 end end
				local newSame1 = oldSame1 + (prev_map[history_key(p2)] == teamNames[t1] and 1 or 0)
				local newSame2 = oldSame2 + (prev_map[history_key(p1)] == teamNames[t2] and 1 or 0)
				local oldV = math.max(0, oldSame1 - maxSame[t1]) + math.max(0, oldSame2 - maxSame[t2])
				local newV = math.max(0, newSame1 - maxSame[t1]) + math.max(0, newSame2 - maxSame[t2])
				violDelta = (newV - oldV) * SHUFFLE_VIOLATION_WEIGHT
			end

			local delta = deltaPair + violDelta
			if delta < -1e-9 then
				-- perform swap
				teams[t1][i1] = p2
				teams[t2][i2] = p1
				local s,_,_ = score_assignment(teams)
				if s < bestScore then bestScore = s end
			end
			::cont::
		end
		return teams, bestScore
	end

	local bestAssign = nil
	local bestScore = math.huge
	for a=1,attempts do
		-- random order
		local order = {}
		for i=1,n do order[i] = peer_list[i] end
		for i=n,2,-1 do local j = math.random(i); order[i], order[j] = order[j], order[i] end
		local teams = make_initial_assignment(order)
		if teams then
			local localScore
			teams, localScore = local_search(teams, 300)
			if localScore < bestScore then bestScore = localScore; bestAssign = teams end
		end
	end


	if not bestAssign then return nil end
	for t=1,#bestAssign do
		for i=#bestAssign[t],2,-1 do
			local j=math.random(i)
			bestAssign[t][i],bestAssign[t][j]=bestAssign[t][j],bestAssign[t][i]
		end
	end
	local sameCounts = {}
	for t=1,#bestAssign do
		local same = 0
		for _, pid in ipairs(bestAssign[t]) do if prev_map and prev_map[history_key(pid)] == teamNames[t] then same = same + 1 end end
		sameCounts[t] = same
	end
	local pairPenalty = 0
	for t=1,#bestAssign do pairPenalty = pairPenalty + pair_penalty_for_set(bestAssign[t], pairCounts, playerKeys) end
	return {teams = bestAssign, sameCounts = sameCounts, pairPenalty = pairPenalty}
end

-- Commands --

-- Helper functions to enable game modes SJAC and SGAC
local function setGameMode(is_sjac, peer_id)
	local old_vehicle_hp = g_savedata.vehicle_hp
	local old_adaptive_hp = g_savedata.adaptive_hp
	local old_min_hp = g_savedata.min_hp
	local old_hp_per_voxel = g_savedata.hp_per_voxel
	local old_max_damage = g_savedata.max_damage
	local old_sunk_depth = g_savedata.sunk_depth
	local old_damage_popup_max_height = g_savedata.damage_popup_max_height
	local old_nameplate_enabled = g_savedata.nameplate_enabled
	local old_infinite_batteries = nil
	local gs = server.getGameSettings()
	if gs then old_infinite_batteries = gs.infinite_batteries end

	g_savedata.game_mode_sjac = is_sjac
	g_savedata.vehicle_hp = is_sjac and 50 or 7000
	g_savedata.adaptive_hp = not is_sjac
	g_savedata.min_hp = is_sjac and 50 or 2000
	if not is_sjac then g_savedata.hp_per_voxel = 3.5 end
	g_savedata.max_damage = is_sjac and 1000 or 3000
	g_savedata.sunk_depth = is_sjac and 1 or 5
	g_savedata.game_time = is_sjac and 15 or 15
	g_savedata.damage_popup_max_height = 15
	g_savedata.nameplate_enabled = is_sjac
	g_savedata.battle_mode = is_sjac and 0 or 1
	server.setGameSetting('infinite_batteries', is_sjac)
	local updated_vehicle_count = reregisterVehicles()

	g_player_status_dirty=true
	queueServerCommand('?wm ground_mode '..(is_sjac and 'false' or 'true'), 1)

	announce(is_sjac and 'SJAC Enable' or 'SGAC Enable', -1)
	announce('vehicle_hp: '..tostring(old_vehicle_hp)..' -> '..tostring(g_savedata.vehicle_hp), peer_id)
	announce('adaptive_hp: '..tostring(old_adaptive_hp)..' -> '..tostring(g_savedata.adaptive_hp), peer_id)
	announce('min_hp: '..tostring(old_min_hp)..' -> '..tostring(g_savedata.min_hp), peer_id)
	if not is_sjac then
		announce('hp_per_voxel: '..tostring(old_hp_per_voxel)..' -> '..tostring(g_savedata.hp_per_voxel), peer_id)
	end
	announce('max_damage: '..tostring(old_max_damage)..' -> '..tostring(g_savedata.max_damage), peer_id)
	announce('sunk_depth: '..tostring(old_sunk_depth)..' -> '..tostring(g_savedata.sunk_depth), peer_id)
	announce('damage_popup_max_height: '..tostring(old_damage_popup_max_height)..' -> '..tostring(g_savedata.damage_popup_max_height), peer_id)
	announce('nameplate_enabled: '..tostring(old_nameplate_enabled)..' -> '..tostring(g_savedata.nameplate_enabled), peer_id)
	announce('infinite_batteries: '..tostring(old_infinite_batteries)..' -> '..tostring(is_sjac), peer_id)
	announce('existing_vehicle_hp updated: '..tostring(updated_vehicle_count)..' vehicles', peer_id)
end

function enableSJAC(peer_id)
	setGameMode(true, peer_id)
end

function enableSGAC(peer_id)
	setGameMode(false, peer_id)
end

local function canChangeFlagSetup(peer_id)
	if g_in_game or g_in_countdown then
		announce('Flag and battle area changes are locked during countdown and battle.', peer_id)
		return false
	end
	return true
end

g_commands={
	{
		name='join',
		auth=true,
		action=function(peer_id, is_admin, is_auth, team_name, target_peer_id)
			team_name = normalizeTeamName(team_name)
			execTargeted(peer_id, is_admin, target_peer_id, function(pid)
				join(pid, team_name, is_admin)
			end)
		end,
		args={
			{name='team_name', type='string', require=false},
			{name='peer_id', type='integer', require=false},
		},
	},
	{
		name='leave',
		auth=true,
		action=function(peer_id, is_admin, is_auth, target_peer_id)
			execTargeted(peer_id, is_admin, target_peer_id, leave)
		end,
		args={
			{name='peer_id', type='integer', require=false},
		},
	},
	{
		name='die',
		auth=true,
		action=function(peer_id, is_admin, is_auth, target_peer_id)
			if not g_in_game then
				announce('Cannot die before game start.', peer_id)
				return
			end
			execTargeted(peer_id, is_admin, target_peer_id, kill)
		end,
		args={
			{name='peer_id', type='integer', require=false},
		},
	},
	{
		name='ready',
		auth=true,
		action=function(peer_id, is_admin, is_auth, target_peer_id)
			if g_in_game then
				announce('Cannot ready after game start.', peer_id)
				return
			end
			if not checkTargetPeerId(target_peer_id, peer_id, is_admin) then return end
			ready(target_peer_id or peer_id)

			if g_savedata.game_mode_sjac == false then
				local character_object_id = server.getPlayerCharacterID(peer_id)
				local EQUIPMENT_TYPE, is_success = server.getCharacterItem(character_object_id, 1)
				if is_success then
                    if EQUIPMENT_TYPE == 0 or EQUIPMENT_TYPE == 27 then
						local is_active = false
						server.setCharacterItem(character_object_id, 1, 27, is_active, 400, 400)
					end
				end
			end
		end,
		args={
			{name='peer_id', type='integer', require=false},
		},
	},
	{
		name='wait',
		auth=true,
		action=function(peer_id, is_admin, is_auth, target_peer_id)
			if g_in_game then
				announce('Cannot wait after game start.', peer_id)
				return
			end
			execTargeted(peer_id, is_admin, target_peer_id, wait)
		end,
		args={
			{name='peer_id', type='integer', require=false},
		},
	},
	{
		name='order',
		auth=true,
		action=function(peer_id, is_admin, is_auth)
			if g_in_game and not g_pause and not g_savedata.order_enabled then
				announce('Cannot order after game start.', peer_id)
				return
			end
			local player=g_players[peer_id]
			if not player then
				-- チーム未参加（観戦者）は、自分でスポーンした車両だけを呼び寄せられる。
				orderSpectatorVehicle(peer_id)
				return
			end
			if not player.alive then
				announce('Dead player cannot order vehicle.', peer_id)
				return
			end
			local vehicle=findVehicle(player.vehicle_id)
			if not vehicle then
				local result=linkOwnedVehicleOnJoin(peer_id)
				if result=='linked' then
					vehicle=findVehicle(player.vehicle_id)
				elseif result~='missing' then
					announce('Cannot order: your existing vehicle is unavailable or in use.', peer_id)
					return
				end
			end
			if not vehicle then
				requestWebMapVehicleRestoreWithAnnounce(peer_id)
				return
			end
			if isDeadGroupVehicle(vehicle.vehicle_id,vehicle.group_id) then
				announce('Cannot order: your vehicle group is being removed.', peer_id)
				return
			end

			local order_target=getOrderTargetMatrix(peer_id)
			if not order_target then
				announce('Failed to get player position.', peer_id)
				return
			end
			server.setGroupPos(vehicle.group_id, order_target)
			requestWebMapVehicleCache(peer_id, vehicle)
			debugAnnounce('Vehicle ordered.', peer_id)
		end,
	},
	{
		name='remove',
		desc='Despawn your registered vehicle group (alias: rm)',
		auth=true,
		action=function(peer_id, is_admin, is_auth)
			local player=g_players[peer_id]
			if not player then
				-- チーム未参加（観戦者）は、自分でスポーンした車両だけを消せる。
				removeSpectatorVehicle(peer_id)
				return
			end

			local vehicle=findVehicle(player.vehicle_id)
			if not vehicle then
				announce('Vehicle not found.', peer_id)
				return
			end

			plannedDespawnVehicleGroup(vehicle.group_id,{vehicle.vehicle_id})
			debugAnnounce('Your vehicle group has been removed.', peer_id)
		end,
	},
	{
		name='popup_hide',
		desc='Toggle teammate vehicle popups for yourself only (alias: ph)',
		auth=true,
		action=function(peer_id, is_admin, is_auth)
			if g_popup_hide_peers[peer_id] then
				g_popup_hide_peers[peer_id]=nil
				announce(isOverlayHidingPopups(peer_id) and 'Teammate vehicle popups: still hidden by WebMapOverlay.' or 'Teammate vehicle popups: shown.', peer_id)
			else
				g_popup_hide_peers[peer_id]=true
				announce('Teammate vehicle popups: hidden.', peer_id)
			end
		end,
	},
	{
		name='start',
		admin=true,
		action=function(peer_id, is_admin, is_auth)
			readyAll(peer_id)
		end,
	},
	{
		name='abort',
		admin=true,
		action=function(peer_id, is_admin, is_auth)
			if g_in_countdown then
				stopCountdown()
			elseif g_in_game then
				-- call finishGame requesting to keep airbase assignments
				finishGame(true)
				notify('Game Aborted', 'Game has been aborted by admin.', 6, -1)
			end
		end,
	},
	{
		name='supply',
		auth=true,
		action=function(peer_id, is_admin, is_auth)
			if g_in_game and not is_admin then
				announce('Cannot call supply after game start.', peer_id)
				return
			end
			spawnSupply(peer_id)
			announce('supply object deployed.', peer_id)
		end,
	},
	{
		name='delete_supply',
		auth=true,
		action=function(peer_id, is_admin, is_auth)
			despawnSupply(peer_id)
		end,
	},
	{
		name='clear_supply',
		admin=true,
		action=function(peer_id, is_admin, is_auth)
			clearSupplies()
			if canChangeFlagSetup(peer_id) then clearFlags() end
			announce('All supplies cleared.', -1)
		end,
	},
	{
		name='carrier',
		desc='Spawn CVN-78: default 300m ahead, or x z heading(deg) y(origin; default 20m)',
		admin=true,
		action=function(peer_id, is_admin, is_auth, x, z, heading, y)
			spawnAircraftCarrier(peer_id,x,z,heading,y)
		end,
		args={
			{name='x', type='number', require=false},
			{name='z', type='number', require=false},
			{name='heading', type='number', require=false},
			{name='y', type='number', require=false},
		},
	},
	{
		name='delete_carrier',
		desc='Remove the three command-spawned CVN-78 sections',
		admin=true,
		action=function(peer_id, is_admin, is_auth)
			deleteAircraftCarrier(peer_id)
		end,
	},
	{
		name='flag',
		changes_flag_setup=true,
		admin=true,
		action=function(peer_id, is_admin, is_auth, name, x, z, y)
			if not name or name=='' then
				announce('Flag name required.', peer_id)
				return
			end
			name = normalizeTeamName(name)
			if name == 'R' or name == 'RE' or name == 'RED' then
				name = 'RED'
			elseif name == 'B' or name == 'BL' or name == 'BLU' or name == 'BLUE' then
				name = 'BLUE'
			end

			if (x==nil)~=(z==nil) then
				announce('Specify both x and z: ?mm flag name [x z [y]]', peer_id)
				return
			end
			if x and z then
				x = tonumber(x)
				z = tonumber(z)
				--yはnilも許容するが、数値なら変換する
				if y ~= nil then
					y = tonumber(y)
				end
				if x and z then
					spawnFlagAt(peer_id, name, x, z, y )
					return
				end
			end
			-- fallback: spawn in front of player
			spawnFlag(peer_id, name)
		end,
		args={
			{name='name', type='string', require=true},
			{name='x', type='number', require=false},
			{name='z', type='number', require=false},
			{name='y', type='number', require=false},
		},
	},
	{
		name='delete_flag',
		changes_flag_setup=true,
		admin=true,
		action=function(peer_id, is_admin, is_auth, name)
			despawnFlag(peer_id, name:upper())
		end,
		args={
			{name='name', type='string', require=true},
		},
	},
	{
		name='clear_flag',
		changes_flag_setup=true,
		admin=true,
		action=function(peer_id, is_admin, is_auth)
			clearFlags()
			announce('All flags cleared.', -1)
		end,
	},
	{
		name='swap_flag',
		changes_flag_setup=true,
		desc='Swap RED and BLUE flag positions (alias sf)',
		admin=true,
		action=function(peer_id, is_admin, is_auth)
			swapFlagPositions(peer_id)
		end,
	},
	{
		name='pause',
		admin=true,
		action=function(peer_id, is_admin, is_auth)
			if not g_in_game then
				announce('Cannot pause before game start.', peer_id)
				return
			end
			if g_pause then return end
			g_pause=true
			notify('Timer Operation', 'Game is paused.', 1, -1)
		end,
	},
	{
		name='resume',
		admin=true,
		action=function(peer_id, is_admin, is_auth)
			if not g_pause then
				announce('Cannot resume when not in pause.', peer_id)
				return
			end
			g_pause=false
			notify('Timer Operation', 'Game is resumed.', 1, -1)
		end,
	},
	{
		name='add_time',
		admin=true,
		action=function(peer_id, is_admin, is_auth, minute)
			if not g_in_game then
				announce('Cannot add time before game start.', peer_id)
				return
			end
			g_timer=g_timer+(minute*60*60//1|0)
			if g_timer>0 then
				local timerMin=g_timer//3600
				notify('Timer Updated', 'The remaining time has been changed to '..tostring(timerMin)..' minutes', 1, -1)
			end
		end,
		args={
			{name='minute', type='number', require=true},
		},
	},
	{
		name='shuffle',
		admin=true,
		action=function(peer_id, is_admin, is_auth, team_count)
			if g_in_game or g_in_countdown then
				announce('Cannot shuffle after game start.', peer_id)
				return
			end
			team_count=team_count or 2
			if team_count < 2 or team_count > #g_default_teams then
				announce('team_count must be between 2 and '..#g_default_teams, peer_id)
				return
			end
			shuffle(team_count)
		end,
		args={
			{name='team_count', type='integer', require=false, min=2, max=#g_default_teams},
		},
	},
	{
		name='reset',
		admin=true,
		action=function(peer_id, is_admin, is_auth)
			for i,player in pairs(g_players) do
				unregisterPopup(player.popup_name)
			end
			for _,debug_player in pairs(g_debug_vehicle_players) do
				unregisterPopup(debug_player.popup_name)
			end
			g_players={}
			g_vehicles={}
			clearDestroyPopups()
			g_debug_vehicle_ids={}
			g_debug_vehicle_players={}
			g_team_status_dirty=true
			ciwsInvalidateFriendlies()
			g_player_status_dirty=true
			clearSupplies()
			clearFlags()
			finishGame(false)
			announce('Reset game.', -1)
		end,
	},
	{
		name='reset_ui',
		auth=true,
		action=function(peer_id, is_admin, is_auth)
			renewUiIds()
			announce('Refresh ui ids.', -1)
		end,
	},
	{
		name='debug1',
		admin=true,
		action=function(peer_id, is_admin, is_auth)
			local assigned, occupied, pending=debugJoinAllVehicles()
			announce('Debug1: '..assigned..' vehicle(s) assigned to BLUE. '
				..occupied..' occupied, '..pending..' waiting for load.', peer_id)
		end,
	},
	{
		name='set',
		admin=true,
		action=function(peer_id, is_admin, is_auth, key, value)
			if not key then
				showSettingsHelp(peer_id)
				return
			end
			local setting_define=findSetting(key)
			if not setting_define then
				announce('Setting "'..key..'" not found.', peer_id)
				return
			end
			if not value then
				announce('Argument not enough. Except ['..setting_define.type..'].', peer_id)
				return
			end
			if (setting_define.key=='battle_mode' or setting_define.key=='game_mode_sjac') and not canChangeFlagSetup(peer_id) then return end
			local value, is_success=validateArg(setting_define, value, peer_id)
			if not is_success then return end
			g_savedata[setting_define.key]=value
			if setting_define.key=='battle_mode' then
				updateCenterFlag()
			elseif setting_define.key=='missile_keep_sec' then
				applyMissileKeepSetting(value)
				sendWebMapMissileKeepSec()
			elseif setting_define.key=='vip_hp_multiplier' then
				refreshVipVehicleHp()
				g_player_status_dirty=true
			elseif setting_define.key=='player_status' then
				g_team_status_dirty=true
				ciwsInvalidateFriendlies()
				g_player_status_dirty=true
			end
			announce(setting_define.name..' set to '..tostring(value), -1)
		end,
		args={
			{name='key', type='string', require=false},
			{name='value', type='string', require=false},
		},
	},
	{
		name='SJAC',
		changes_flag_setup=true,
		desc='SJAC command placeholder',
		admin=true,
		action=function(peer_id, is_admin, is_auth, ...)
			enableSJAC(peer_id)
		end,
	},
	{
		name='SGAC',
		changes_flag_setup=true,
		desc='SGAC command placeholder',
		admin=true,
		action=function(peer_id, is_admin, is_auth, ...)
			enableSGAC(peer_id)
		end,
	},
	{
		name='battle_mode',
		changes_flag_setup=true,
		desc='Set battle mode: 0=default, 1=center flag',
		admin=true,
		action=function(peer_id, is_admin, is_auth, mode)
			g_savedata.battle_mode = mode
			updateCenterFlag()
			announce('Battle mode set to '..tostring(mode), -1)
		end,
		args={
			{name='mode', type='integer', min=0, max=1, require=true},
		},
	},
	{
		name='dismiss',
		admin=true,
		action=function(peer_id, is_admin, is_auth, team_name)
			dismiss(team_name, peer_id)
		end,
		args={
			{name='team_name', type='string', require=true},
		},
	},
	{
		name='vip',
		desc='Set VIP: RED (r/re/red) / BLUE (b/bl/blu/blue) [peer_id]. The team loses when its VIP is defeated; OFF disables.',
		admin=true,
		action=function(peer_id, is_admin, is_auth, team_name, target_peer_id)
			local vip_team_aliases={
			r='RED', re='RED', red='RED',
			b='BLUE', bl='BLUE', blu='BLUE', blue='BLUE',
			off='OFF',
			}
			local team=vip_team_aliases[string.lower(team_name or '')]
			local old_vip_steam_id=g_vip.steam_id
			if team=='OFF' then
				g_vip={team='OFF',steam_id=nil,defeated_teams={}}
				refreshVehicleHpForSteamId(old_vip_steam_id)
				refreshIffNameTokens()
				g_player_status_dirty=true
				announce('VIP rule disabled.', -1)
				return
			end
			if team~='RED' and team~='BLUE' then
				announce('VIP team must be RED, BLUE, or OFF.', peer_id)
				return
			end
			if not target_peer_id then
				announce('Argument not enough. Except [peer_id].', peer_id)
				return
			end
			local target=g_players[target_peer_id]
			if not target then
				announce('Joined player not found. peer_id:'..tostring(target_peer_id), peer_id)
				return
			end
			if target.team~=team then
				announce('VIP player must belong to team '..team..'.', peer_id)
				return
			end
			local steam_id=getPlayerSteamId(target_peer_id)
			if not steam_id then
				announce('SteamID64 not found for peer_id:'..tostring(target_peer_id), peer_id)
				return
			end
			g_vip={team=team,steam_id=steam_id,defeated_teams={}}
			refreshVehicleHpForSteamId(old_vip_steam_id)
			refreshVehicleHpForSteamId(steam_id)
			refreshIffNameTokens()
			g_player_status_dirty=true
			announce('VIP set: '..target.name..' ('..team..'). '..team..' loses if the VIP is defeated.', -1)
		end,
		args={
			{name='team', type='string', require=true},
			{name='peer_id', type='integer', require=false},
		},
	},
	{
		name='iff create',
		desc='現在位置にIFF送信機を1機スポーンする',
		admin=false,
		action=function(peer_id, is_admin, is_auth)
			createIffSenderAt(peer_id)
		end,
	},
	{
		name='iff create all',
		desc='既存のIFF送信機を全削除し、固定4拠点に再スポーンする',
		admin=false,
		action=function(peer_id, is_admin, is_auth)
			createIffSender(peer_id)
		end,
	},
	{
		name='iff delete',
		desc='最寄りのIFF送信機を1機削除する',
		admin=false,
		action=function(peer_id, is_admin, is_auth)
			deleteIffSenderNearest(peer_id)
		end,
	},
	{
		name='iff delete all',
		desc='スポーン中のIFF送信機をすべて削除する',
		admin=false,
		action=function(peer_id, is_admin, is_auth)
			deleteIffSender(peer_id)
		end,
	},
	{
		name='iff list',
		desc='スポーン中のIFF送信機の一覧と座標を表示する',
		admin=false,
		action=function(peer_id, is_admin, is_auth)
			showIffList(peer_id)
		end,
	},
	{
		name='sit',
		auth=true,
		action=function(peer_id, is_admin, is_auth, vehicle_id)
			local player=g_players[peer_id]
			if not player or not player.alive then
				return
				announce('Cannot sit because player not found or dead.', peer_id)
			end
			local target_vehicle_id = vehicle_id or player.vehicle_id

			if player.vehicle_id then
				local vehicle_seat = getVehicleSeat(target_vehicle_id)
				if vehicle_seat then
					local object_id,is_success = server.getPlayerCharacterID(peer_id)
					if is_success then
						server.setSeated(object_id, vehicle_seat.vehicle_id, vehicle_seat.voxel_position.x, vehicle_seat.voxel_position.y, vehicle_seat.voxel_position.z)
						--座席に座ることができました
						announce('You are now seated in the vehicle.', peer_id)
					end
				else
					--ビークルが見つからないため、座ることができませんでした
					announce('Cannot sit because vehicle not found.', peer_id)
				end
			else
				--ビークルがリンクされていないため、座ることができませんでした
				announce('Cannot sit because vehicle is not linked.', peer_id)
			end
		end,
	},
	{
		name='give',
		auth=true,
		action=function(peer_id, is_admin, is_auth)
            object_id, is_success = server.getPlayerCharacterID(peer_id)
			local is_active = false
			server.setCharacterItem(object_id, 2, 15, is_active, 100, 100)
			server.setCharacterItem(object_id, 3, 6, is_active, 0, 0)
			server.setCharacterItem(object_id, 4, 8, is_active, 0, 0)
			server.setCharacterItem(object_id, 5, 17, is_active, 100, 100)
			server.setCharacterItem(object_id, 6, 11, is_active, 100, 100)
		end,

	},
	{
		name='airports_resolve',
		desc='Resolve airports coordinates from tile names',
		admin=true,
		action=function(peer_id, is_admin, is_auth)
			resolveAirports(peer_id)
		end,
	},
	{
		name='airports_list',
		desc='List airports entries',
		auth=true,
		action=function(peer_id, is_admin, is_auth)
			local text='Airports ('..tostring(#airports)..'):\n'
			for i, ap in ipairs(airports) do
				text = text .. string.format(' #%d tile=%s name=%s x=%.0f z=%.0f\n', i, ap.tile or '', ap.name or '', ap.x or 0, ap.z or 0)
			end

			announce(text, peer_id)
		end,
	},
	{
		name='shuffle_airbase',
		changes_flag_setup=true,
		desc='Select two nearby airbases and assign them to RED and BLUE (arg: range)',
		admin=true,
		action=function(peer_id, is_admin, is_auth, range)
			range = tonumber(range) or 20000
			assignAirbases(peer_id, range)
		end,
		args={
			{name='range', type='number', require=false},
		},
	},
	{
		name='shuffle_ground_base',
		changes_flag_setup=true,
		desc='Select a random ground base pair and assign them to RED and BLUE (alias sg)',
		admin=true,
		action=function(peer_id, is_admin, is_auth)
			assignGroundBase(peer_id)
		end,
	},
	-- DEBUG ONLY: Remove this command and debugGroundBases() after coordinate verification.
	{
		name='debug_ground_base',
		changes_flag_setup=true,
		desc='DEBUG: display all ground base flags and centers',
		admin=true,
		action=function(peer_id, is_admin, is_auth)
			debugGroundBases(peer_id)
		end,
	},
	{
		name='tp',
		desc='Teleport to your team\'s carrier bridge, or its assigned flag',
		auth=true,
		action=function(peer_id, is_admin, is_auth)
			teleportPlayerToAssignedFlag(peer_id)
		end,
	},
}

g_iff_spawn_positions={
	{2768,   5, -30222},
	{-20750, 5, -30100},
	{-18855, 5,  -5100},
	{10745,  5,  -8500},
}

-- 旗(空母)に合わせた IFF の自動配置。IFF アンテナの電波範囲は 20km。
g_iff_north_z=50000          -- z がこれより大きい位置を北極とみなす
g_iff_pair_max_distance=40000 -- 2隻の距離がこれ以下なら2隻目と黄2台(ひし形)を置く
g_iff_carrier_depth=5        -- 空母の旗から下へずらす量(空母の船体の内側)
g_iff_land_depth=15          -- 陸の旗から下へずらす量(地面の下)
g_iff_min_y=1                -- 海面より上に置くための下限
g_iff_side_y=5               -- 黄(ひし形の左右)の IFF の高さ

-- Resolve airports coordinates from tile names.
-- If airport.x and airport.z are 0 or nil, try to get world coordinates using server.getTileTransform.
-- Returns number of resolved entries.
function resolveAirports(exec_peer_id)
	local resolved = 0
	for i, ap in ipairs(airports) do
		if ap then
			local need = (not ap.x or ap.x==0) and (not ap.z or ap.z==0)
			if need then
				local transform = matrix.translation(0,0,0)
				local tile_name = "data/tiles/"..tostring(ap.tile)..".xml"
				local transform_matrix, is_success = server.getTileTransform(transform, tile_name)
				if is_success then
					local tx, ty, tz = matrix.position(transform_matrix)
					ap.x = tx
					ap.z = tz
					resolved = resolved + 1
				else
					announce('Failed to resolve tile '..tostring(ap.tile), exec_peer_id)
				end
			end
		end
	end
	if exec_peer_id then
		announce('Airports resolved: '..tostring(resolved), exec_peer_id)
	end
	return resolved
end

-- Helper: compute 2D distance between airports (x,z)
local function _airbase_dist(ax, az, bx, bz)
	local dx = (tonumber(ax) or 0) - (tonumber(bx) or 0)
	local dz = (tonumber(az) or 0) - (tonumber(bz) or 0)
	return math.sqrt(dx*dx + dz*dz)
end

-- Choose a pair of airbases: pick A randomly, then pick B randomly among those within range.
-- If none within range, pick the nearest other airbase.
function chooseAirbasePair(range)
	range = tonumber(range) or 20000
	if not airports or #airports < 2 then return nil end
	local min_pair_dist = 5000
	local max_retry = 2
	-- find indices with valid coordinates
	local valid_idxs = {}
	for i, ap in ipairs(airports) do
		if ap and ap.x and ap.z and tonumber(ap.x) and tonumber(ap.z) then
			table.insert(valid_idxs, i)
		end
	end
	if #valid_idxs < 2 then return nil end

	local fallback_pair = nil
	local fallback_dist = -1
	for _=1,max_retry do
		local a_idx = valid_idxs[math.random(1, #valid_idxs)]
		local a = airports[a_idx]

		-- collect candidates within range
		local candidates = {}
		for _, j in ipairs(valid_idxs) do
			if j ~= a_idx then
				local ap = airports[j]
				local d = _airbase_dist(a.x, a.z, ap.x, ap.z)
				if d <= range then table.insert(candidates, j) end
			end
		end

		local b_idx = nil
		if #candidates > 0 then
			b_idx = candidates[math.random(1, #candidates)]
		else
			-- find nearest
			local bestd = math.huge
			for _, j in ipairs(valid_idxs) do
				if j ~= a_idx then
					local ap = airports[j]
					local d = _airbase_dist(a.x, a.z, ap.x, ap.z)
					if d < bestd then bestd = d; b_idx = j end
				end
			end
		end

		if b_idx then
			local dist = _airbase_dist(airports[a_idx].x, airports[a_idx].z, airports[b_idx].x, airports[b_idx].z)
			local pair = { a_idx = a_idx, a = airports[a_idx], b_idx = b_idx, b = airports[b_idx] }
			if dist > fallback_dist then
				fallback_dist = dist
				fallback_pair = pair
			end
			-- if within 5km, reshuffle
			if dist > min_pair_dist then
				return pair
			end
		end
	end

	-- all retries resulted in <=5km pairs; return the farthest fallback
	return fallback_pair
end

-- Assign airbases to RED/BLUE and spawn flags. This is the main function for shuffle_airbase.
function assignAirbases(peer_id, range)
	local pair = chooseAirbasePair(range)
	if not pair then
		announce('Failed to choose airbases. Check airports configuration.', peer_id)
		return false
	end

	-- spawn flags for teams (pass team name as requested, do NOT pass y)
	spawnFlagAt(peer_id, "RED", pair.a.x, pair.a.z, pair.a.y,true)
	spawnFlagAt(peer_id, "BLUE", pair.b.x, pair.b.z, pair.b.y,true)

	announce('Airbases assigned: RED='..tostring(pair.a.name)..' BLUE='..tostring(pair.b.name), -1)
	return true
end

-- Select a random ground base pair and assign its two points to RED/BLUE.
function assignGroundBase(peer_id)
	if not ground_base or #ground_base == 0 then
		announce('No ground base is configured.', peer_id)
		return false
	end

	local base = pickGroundBase()
	local points = base and base.points
	if not points or not points[1] or not points[2] then
		announce('Invalid ground base configuration.', peer_id)
		return false
	end

	local red = points[1]
	local blue = points[2]
	clearFlagAssignments(false, peer_id)
	spawnFlagAtAdjustedAltitude(peer_id, 'RED', red.x, red.z, red.y, 10)
	spawnFlagAtAdjustedAltitude(peer_id, 'BLUE', blue.x, blue.z, blue.y, 10)

	g_savedata.last_ground_base = base.name
	announce('Ground base assigned: RED='..tostring(red.name)..' BLUE='..tostring(blue.name), -1)
	return true
end

-- 前回のペアと中点がこれより近いペアは、シャッフルで選ばない(m)。
g_ground_base_min_shift = 3000

function groundBaseCenter(base)
	local points = base and base.points
	if not points or not points[1] or not points[2] then return nil end
	return ((tonumber(points[1].x) or 0) + (tonumber(points[2].x) or 0)) / 2,
		((tonumber(points[1].z) or 0) + (tonumber(points[2].z) or 0)) / 2
end

-- 前回と同じペアと、前回の中点から g_ground_base_min_shift 未満のペアを除いて選ぶ。
-- 候補がなくなったら、前回と同じペアだけを除いて選ぶ。
function pickGroundBase()
	local last
	for _, base in ipairs(ground_base) do
		if g_savedata.last_ground_base ~= nil and base.name == g_savedata.last_ground_base then last = base end
	end
	local last_x, last_z = groundBaseCenter(last)
	local far, other = {}, {}
	for _, base in ipairs(ground_base) do
		if base ~= last then
			table.insert(other, base)
			local x, z = groundBaseCenter(base)
			if not last_x or not x or math.sqrt((x - last_x)^2 + (z - last_z)^2) >= g_ground_base_min_shift then
				table.insert(far, base)
			end
		end
	end
	local candidates = #far > 0 and far or (#other > 0 and other or ground_base)
	return candidates[math.random(1, #candidates)]
end

-- DEBUG ONLY: Remove this function after coordinate verification.
-- Display every ground base point and the midpoint of each pair at once.
function debugGroundBases(peer_id)
	if not ground_base or #ground_base == 0 then
		announce('No ground base is configured.', peer_id)
		return false
	end

	clearFlags()
	g_flag_assignments = { RED = nil, BLUE = nil, CENTER = nil }
	g_debug_flag_radii = {}

	local displayed = 0
	for i, base in ipairs(ground_base) do
		local points = base and base.points
		if points and points[1] and points[2] then
			for point_index, point in ipairs(points) do
				local team_name = point_index == 1 and 'RED' or 'BLUE'
				local flag_name = team_name..'_'..tostring(base.name or i)..'_'..tostring(point.name or point_index)
				spawnFlagAt(peer_id, flag_name, point.x, point.z, point.y, true)
				displayed = displayed + 1
			end

			local center_x = ((tonumber(points[1].x) or 0) + (tonumber(points[2].x) or 0)) / 2
			local center_z = ((tonumber(points[1].z) or 0) + (tonumber(points[2].z) or 0)) / 2
			local center_y = ((tonumber(points[1].y) or 0) + (tonumber(points[2].y) or 0)) / 2
			local center_name = 'DEBUG_CENTER_'..tostring(base.name or i)
			local dx = (tonumber(points[1].x) or 0) - (tonumber(points[2].x) or 0)
			local dz = (tonumber(points[1].z) or 0) - (tonumber(points[2].z) or 0)
			g_debug_flag_radii[string.upper(center_name)] = math.sqrt(dx * dx + dz * dz) / 2 * 1.5
			spawnCenterFlagAtAdjustedAltitude(peer_id, center_name, center_x, center_z, center_y)
			displayed = displayed + 1
		end
	end

	announce('DEBUG ground bases displayed: '..tostring(displayed)..' flags', -1)
	return true
end

-- Clear airbase assignments and remove flags (unless preserve==true)
function clearFlagAssignments(preserve, peer_id)
	if preserve then return end
	-- remove flag markers 'RED' and 'BLUE' (use upper-case names to match spawn usage)
	despawnFlag(peer_id or -1, 'RED')
	despawnFlag(peer_id or -1, 'BLUE')
	cancelPendingCenterFlagSpawns()
	despawnFlag(peer_id or -1, 'CENTER')
	g_flag_assignments = { RED = nil, BLUE = nil, CENTER = nil }
end

-- Get assigned flag for a team (team may be 'RED'/'red'/'Red')
function getAssignedFlagForTeam(team)
	if not team then return nil end
	local t = string.upper(team)
	return g_flag_assignments[t]
end

-- Teleport a player to their team's assigned flag (y uses flag entry y if present, otherwise 20)
function teleportPlayerToAssignedFlag(peer_id)
	local player = g_players[peer_id]
	if not player then
		announce('Player not found.', peer_id)
		return false
	end
	local team = player.team
	if not team then
		announce('You are not assigned to a team.', peer_id)
		return false
	end
	-- 自チームの空母があれば艦橋の中（前方の窓際）へ移動する。
	local carrier=getAircraftCarrierState(team)
	local stern=carrier.ciws_components and carrier.ciws_components['13']
	local stern_transform=stern and carrier.transforms[stern]
	if #carrier.vehicle_ids>0 and stern_transform then
		local offset=g_aircraft_carrier_tp_offset
		local base=matrix.multiply(stern_transform,matrix.translation(0,0,112.25))
		server.setPlayerPos(peer_id, matrix.multiply(base,matrix.translation(offset.x,offset.y,offset.z)))
		announce('Teleported to your carrier bridge.', peer_id)
		return true
	end
	local assigned = getAssignedFlagForTeam(team)
	if not assigned then
		announce('No flag assigned for your team.', peer_id)
		return false
	end
	local y = assigned.y or 20
	local pos = matrix.translation(assigned.x or 0, y, assigned.z or 0)
	server.setPlayerPos(peer_id, pos)
	announce('Teleported to your team flag: '..tostring(assigned.name), peer_id)
	return true
end

function createIffSenderAt(peer_id)
	local pos, is_success=server.getPlayerPos(peer_id)
	if not is_success then
		announce('Failed to get player position.', peer_id)
		return
	end
	local vehicle_id=spawnAddonVehicle('iff_sender', pos)
	if vehicle_id then
		table.insert(g_savedata.iff_vehicles, vehicle_id)
		g_iff_keypad_cache={}  -- 追加した IFF にも全キーを書き込む
		announce('IFF sender spawned. vehicle_id='..vehicle_id, peer_id)
	else
		announce('IFF sender spawn failed.', peer_id)
	end
	showIffList(peer_id)
end

-- 固定 4 地点へ IFF を置く(既存の IFF は消さない)。
function spawnFixedIffSenders(peer_id)
	for _,p in ipairs(g_iff_spawn_positions) do
		local pos=matrix.translation(p[1], p[2], p[3])
		local vehicle_id=spawnAddonVehicle('iff_sender', pos)
		if vehicle_id then
			table.insert(g_savedata.iff_vehicles, vehicle_id)
			announce('IFF sender spawned. vehicle_id='..vehicle_id, peer_id)
		else
			announce('IFF sender spawn failed at '..p[1]..','..p[3], peer_id)
		end
	end
	g_iff_keypad_cache={}
end

function createIffSender(peer_id)
	deleteIffSender()
	spawnFixedIffSenders(peer_id)
	-- 北極判定はしない。次に旗が北極内へ置かれたときに、陸側は再び消える。
	g_savedata.iff_fixed_auto_removed=false
	if peer_id then showIffList(peer_id) end
end

function deleteIffSender(peer_id)
	-- 手動で消したら、自動で消した固定 IFF の復活はしない。
	g_savedata.iff_fixed_auto_removed=false
	if g_savedata.iff_vehicles and #g_savedata.iff_vehicles>0 then
		local to_despawn={}
		for _,vid in ipairs(g_savedata.iff_vehicles) do
			to_despawn[vid]=true
		end
		g_iff_vehicles={}
		g_savedata.iff_vehicles=g_iff_vehicles
		for vid in pairs(to_despawn) do
			plannedDespawnVehicle(vid)
		end
		g_iff_keypad_cache={}
		announce('IFF senders despawned.', peer_id or -1)
	else
		if peer_id then
			announce('IFF sender not found.', peer_id)
		end
	end
	if peer_id then showIffList(peer_id) end
end

function deleteIffSenderNearest(peer_id)
	g_savedata.iff_fixed_auto_removed=false
	if not g_savedata.iff_vehicles or #g_savedata.iff_vehicles==0 then
		announce('IFF sender not found.', peer_id)
		showIffList(peer_id)
		return
	end
	local player_pos, is_success=server.getPlayerPos(peer_id)
	if not is_success then
		announce('Failed to get player position.', peer_id)
		return
	end
	local px,_,pz=matrix.position(player_pos)
	local nearest_vid=nil
	local nearest_dist=math.huge
	for _,vid in ipairs(g_savedata.iff_vehicles) do
		local vpos, ok=server.getVehiclePos(vid)
		if ok then
			local vx,_,vz=matrix.position(vpos)
			local dx=px-vx
			local dz=pz-vz
			local dist=dx*dx+dz*dz
			if dist<nearest_dist then
				nearest_dist=dist
				nearest_vid=vid
			end
		end
	end
	if nearest_vid then
		plannedDespawnVehicle(nearest_vid)
		for i=#g_savedata.iff_vehicles,1,-1 do
			if g_savedata.iff_vehicles[i]==nearest_vid then table.remove(g_savedata.iff_vehicles,i) end
		end
		announce('IFF sender despawned. vehicle_id='..nearest_vid, peer_id)
	else
		announce('IFF sender not found.', peer_id)
	end
	showIffList(peer_id)
end

function showIffList(peer_id)
	local dynamic=g_savedata.iff_dynamic_vehicles or {}
	if (not g_savedata.iff_vehicles or #g_savedata.iff_vehicles==0) and #dynamic==0 then
		announce('IFF senders: none', peer_id)
		return
	end
	local text='IFF senders ('..#g_savedata.iff_vehicles..'):\n'
	for i,vid in ipairs(g_savedata.iff_vehicles) do
		local pos, ok=server.getVehiclePos(vid)
		if ok then
			local x,y,z=matrix.position(pos)
			text=text..string.format(' #%d vid=%d x=%.0f y=%.0f z=%.0f\n', i, vid, x, y, z)
		else
			text=text..string.format(' #%d vid=%d (invalid)\n', i, vid)
		end
	end
	if #dynamic>0 then
		text=text..'Flag IFF senders ('..#dynamic..'):\n'
		for i,e in ipairs(dynamic) do
			text=text..string.format(' #%d vid=%d x=%.0f y=%.0f z=%.0f\n', i, e.vehicle_id, e.x, e.y, e.z)
		end
	end
	announce(text, peer_id)
end

-- 全 IFF(固定 + 旗用)の vehicle_id を返す。
function getAllIffVehicleIds()
	local ids={}
	for _,vid in ipairs(g_iff_vehicles) do ids[#ids+1]=vid end
	for _,e in ipairs(g_savedata.iff_dynamic_vehicles or {}) do ids[#ids+1]=e.vehicle_id end
	return ids
end

-- 固定 IFF または旗用 IFF の vehicle_id か。
function isIffSenderVehicle(id)
	for _,vid in ipairs(g_savedata.iff_vehicles or {}) do
		if vid==id then return true end
	end
	for _,e in ipairs(g_savedata.iff_dynamic_vehicles or {}) do
		if e.vehicle_id==id then return true end
	end
	return false
end

function isIffNorth(z)
	return z~=nil and z>g_iff_north_z
end

-- RED/BLUE の旗の配置を記録する。1隻目 = 相手の旗がまだ無いときに置いた側。
function noteIffFlagPlaced(name)
	local other=name=='RED' and 'BLUE' or 'RED'
	local first=g_savedata.iff_first_team
	if not g_flag_assignments[other] then
		g_savedata.iff_first_team=name
	elseif not first or not g_flag_assignments[first] then
		g_savedata.iff_first_team=other
	end
	g_iff_layout_dirty=true
end

-- 旗(空母)の IFF を置く位置。空母は常に、陸の旗は北極のときだけ。
function getIffFlagPosition(name)
	local a=g_flag_assignments[name]
	if not a or not a.x or not a.z then return nil end
	local flag=g_savedata.flag_vehicles[name]
	local on_carrier=flag and flag.on_carrier
	if not on_carrier and not isIffNorth(a.z) then return nil end
	local depth=on_carrier and g_iff_carrier_depth or g_iff_land_depth
	local y=math.max((tonumber(a.y) or g_iff_side_y)-depth, g_iff_min_y)
	return {x=a.x, y=y, z=a.z}
end

-- 両方の旗の位置から必要な IFF の位置を計算し直す。
function computeIffLayout()
	local first=g_savedata.iff_first_team
	if first and not g_flag_assignments[first] then first=nil end
	if not first then
		if g_flag_assignments.RED then first='RED' elseif g_flag_assignments.BLUE then first='BLUE' end
	end
	g_savedata.iff_first_team=first
	if not first then return {} end
	local second=first=='RED' and 'BLUE' or 'RED'
	local p1=getIffFlagPosition(first)
	local p2=getIffFlagPosition(second)
	if p1 and p2 then
		local dx=p2.x-p1.x
		local dz=p2.z-p1.z
		local d=math.sqrt(dx*dx+dz*dz)
		-- 40km を超えて離れているときは 1隻目だけ。
		if d>g_iff_pair_max_distance or d<1 then return {p1} end
		-- ひし形は両方の旗が北極にあるときだけ。それ以外は旗ごとに 1台。
		local a1,a2=g_flag_assignments[first],g_flag_assignments[second]
		if not (isIffNorth(a1.z) and isIffNorth(a2.z)) then return {p1,p2} end
		-- 中点から 2隻を結ぶ線に垂直な方向へ d/2 ずらした 2点(黄)でひし形にする。
		local mx,mz=(p1.x+p2.x)/2,(p1.z+p2.z)/2
		local nx,nz=-dz/2,dx/2
		return {
			p1, p2,
			{x=mx+nx, y=g_iff_side_y, z=mz+nz},
			{x=mx-nx, y=g_iff_side_y, z=mz-nz},
		}
	end
	return {p1 or p2}
end

-- 旗(空母)に合わせて IFF を差分で置き直し、北極のときは固定 IFF を消す/戻す。
function updateIffLayout()
	g_iff_layout_dirty=false
	g_savedata.iff_dynamic_vehicles=g_savedata.iff_dynamic_vehicles or {}
	local dynamic=g_savedata.iff_dynamic_vehicles
	local wanted=computeIffLayout()
	local changed=false

	local used={}
	local missing={}
	for _,w in ipairs(wanted) do
		local found=nil
		for i,e in ipairs(dynamic) do
			if not used[i] and math.abs(e.x-w.x)<1 and math.abs(e.y-w.y)<1 and math.abs(e.z-w.z)<1 then
				found=i
				break
			end
		end
		if found then used[found]=true else missing[#missing+1]=w end
	end
	for i=#dynamic,1,-1 do
		if not used[i] then
			plannedDespawnVehicle(dynamic[i].vehicle_id)
			table.remove(dynamic,i)
			changed=true
		end
	end
	for _,w in ipairs(missing) do
		local vehicle_id=spawnAddonVehicle('iff_sender', matrix.translation(w.x, w.y, w.z))
		if vehicle_id then
			dynamic[#dynamic+1]={vehicle_id=vehicle_id, x=w.x, y=w.y, z=w.z}
			changed=true
		else
			announce(string.format('Flag IFF sender spawn failed at %.0f,%.0f', w.x, w.z), -1)
		end
	end

	-- 両方の旗が北極にあるとき、メイン島(北極より南)の固定 IFF は届かないので消す。
	local red=g_flag_assignments.RED
	local blue=g_flag_assignments.BLUE
	local both_north=red and blue and isIffNorth(red.z) and isIffNorth(blue.z)
	if both_north then
		local removed=false
		for i=#g_savedata.iff_vehicles,1,-1 do
			local vid=g_savedata.iff_vehicles[i]
			local pos,ok=server.getVehiclePos(vid)
			local z=nil
			if ok then
				local _,_,vz=matrix.position(pos)
				z=vz
			end
			if not isIffNorth(z) then
				plannedDespawnVehicle(vid)
				table.remove(g_savedata.iff_vehicles,i)
				removed=true
			end
		end
		if removed then
			g_savedata.iff_fixed_auto_removed=true
			changed=true
		end
	elseif g_savedata.iff_fixed_auto_removed then
		-- どちらかの旗が北極より南に戻ったら固定 IFF を戻す。
		g_savedata.iff_fixed_auto_removed=false
		spawnFixedIffSenders(-1)
		changed=true
	end

	if changed then g_iff_keypad_cache={} end
end

g_command_aliases={
	j='join',
	l='leave',
	r='ready',
	o='order',
	rm='remove',
	ph='popup_hide',
	s='start',
	f='flag',
	sf='swap_flag',
	sh='shuffle',
	sh2='shuffle2',
	sa='shuffle_airbase',
	sg='shuffle_ground_base',
	dgb='debug_ground_base',
	sjac='SJAC',
	sgac='SGAC',
	bm='battle_mode',
}

-- shuffle2  shuffle
table.insert(g_commands, {
	name='shuffle2',
	desc='Shuffle players (alternate command, alias sh2)',
	admin=true,
	action=function(peer_id, is_admin, is_auth, ...)
		if g_in_game or g_in_countdown then
			announce('Cannot shuffle2 after game start.', peer_id)
			return
		end
		local args={...}
		local team_count = tonumber(args[1]) or 2
		shuffle2(team_count, peer_id)
	end,
})



function findCommand(command)
	command=g_command_aliases[command] or command
	for i,command_define in ipairs(g_commands) do
		if command_define.name==command then
			return command_define
		end
	end
end

function findSetting(key)
	key=g_setting_aliases[key] or key
	for i,setting_define in ipairs(g_settings) do
		if setting_define.key==key then
			return setting_define
		end
	end
end


function showHelp(peer_id, is_admin, is_auth)
	local commands_help='Commands:\n'
	local any_commands=false
	for i,command_define in ipairs(g_commands) do
		if checkAuth(command_define, is_admin, is_auth) then
			local args=''
			if command_define.args then
				for i,arg in ipairs(command_define.args) do
					if arg.require then
						args=args..' ['..arg.name..']'
					else
						args=args..' ('..arg.name..')'
					end
				end
			end
			local desc_str=command_define.desc and '  -- '..command_define.desc or ''
			commands_help=commands_help..'  - ?mm '..command_define.name..args..desc_str..'\n'
			any_commands=true
		end
	end
	if any_commands then
		announce(commands_help, peer_id)
	else
		announce('Permitted command is not found.', peer_id)
	end
end

function showSettings(peer_id)
	local settings_help='Settings:\n'
	for i,setting_define in ipairs(g_settings) do
		local value=g_savedata[setting_define.key]
		settings_help=settings_help..'  - '..setting_define.name..': '..tostring(value)..'\n'
	end
	announce(settings_help, peer_id)
end

function showSettingsHelp(peer_id)
	local settings_help='Setting commands:\n'
	for i,setting_define in ipairs(g_settings) do
		settings_help=settings_help..'  - ?mm set '..setting_define.key..': ['..setting_define.type..']\n'
	end
	announce(settings_help, peer_id)
end

function checkAuth(command, is_admin, is_auth)
	return is_admin or (not command.admin and (is_auth or not command.auth))
end

function checkTargetPeerId(target_peer_id, peer_id, is_admin)
	if not target_peer_id then return true end
	if not is_admin then
		announce('Permission denied. Only admin can specify target_peer_id.', peer_id)
		return false
	end
	local _, is_success=server.getPlayerName(target_peer_id)
	if not is_success then
		announce('Invalid peer_id.', peer_id)
		return false
	end
	return true
end

function scheduleAutoBattle(peer_id)
	if not g_savedata.auto_battle then
		g_auto_battle_state=nil
		return
	end
	g_auto_battle_state={phase='wait_shuffle', timer=60*30, last_countdown=nil}
	announce('Auto battle queued: shuffle in 30 seconds.', peer_id or -1)
end

function processAutoBattle()
	local state=g_auto_battle_state
	if not state then return end
	if g_in_game or g_in_countdown then return end

	state.timer=state.timer-1
	local remain_sec=math.ceil(state.timer/60)
	if remain_sec<0 then remain_sec=0 end
	if (remain_sec%10==0 or remain_sec<=5) and state.last_countdown~=remain_sec then
		local phase_label = state.phase=='wait_shuffle' and 'shuffle' or 'teleport'
		announce('Auto battle countdown ('..phase_label..'): '..tostring(remain_sec), -1)
		state.last_countdown=remain_sec
	end
	if state.timer>0 then return end

	if state.phase=='wait_shuffle' then
		shuffle2(2, 0)
		assignAirbases(0, 20000)
		state.phase='wait_teleport'
		state.timer=60*10
		state.last_countdown=nil
		announce('Auto battle queued: teleport in 10 seconds.', -1)
		return
	end

	if state.phase=='wait_teleport' then
		for _,pending in ipairs(g_pending_center_flag_spawns) do
			if pending.team_placement then return end
		end
		for _,vehicle in ipairs(g_vehicles) do
			if vehicle then
				vehicle.alive=false
			end
		end
		for peer_id,player in pairs(g_players) do
			if player and player.team and not player.logged_out then
				local assigned=getAssignedFlagForTeam(player.team)
				if assigned then
					teleportPlayerToAssignedFlag(peer_id)
				end
			end
		end
		g_auto_battle_state=nil
	end
end

-- Callbacks --

function onCreate(is_world_create)
	g_savedata.ciws_validation=nil -- Remove retired remote-control state; auto-defence registration is separate.
	ciwsThreatRestore()
	for k,v in pairs(g_default_savedata) do
		if g_savedata[k]==nil then
			g_savedata[k]=v
		end
	end
	-- Carrier HP moved to a 60x unit (g_carrier_damage_multiplier). 旧単位（3000）のセーブを
	-- 一度だけ移す（印は既定値に入れない: 上の取り込みで先に立ち、移行が飛ばされるため）。
	-- 以後は ?mm set carrier_hp 3000 も有効。
	if not g_savedata.carrier_hp_x60 then
		if g_savedata.carrier_hp==3000 then g_savedata.carrier_hp=60000 end
		g_savedata.carrier_hp_x60=true
	end
	-- 旧初期値を一度だけ変更し、以後の明示的な 60000 は保持する。
	if not g_savedata.carrier_hp_default_30000 then
		if g_savedata.carrier_hp==60000 then g_savedata.carrier_hp=30000 end
		g_savedata.carrier_hp_default_30000=true
	end

	-- 互換性維持: 旧キー `auto_sit_on_spawn` を新キー `auto_link_on_spawn` に移行
	if g_savedata.auto_sit_on_spawn~=nil and g_savedata.auto_link_on_spawn==nil then
		g_savedata.auto_link_on_spawn = g_savedata.auto_sit_on_spawn
	end
	local missile_keep_sec=tonumber(g_savedata.missile_keep_sec)
	if not missile_keep_sec or missile_keep_sec~=missile_keep_sec or math.abs(missile_keep_sec)==math.huge then
		missile_keep_sec=60
	end
	g_savedata.missile_keep_sec=clamp(missile_keep_sec//1|0,0,1200)
	g_savedata.dead_groups=g_savedata.dead_groups or {}
	g_savedata.group_parents=g_savedata.group_parents or {}
	g_savedata.group_parent_positions=g_savedata.group_parent_positions or {}
	g_dead_groups=g_savedata.dead_groups
	g_group_parents=g_savedata.group_parents
	g_group_members={}
	g_group_parent_positions=g_savedata.group_parent_positions
	for vehicle_id,contact in pairs(g_ciws_contacts) do
		if contact.group_id~=nil then rememberGroupVehicle(contact.group_id,vehicle_id) end
	end
	restoreDeadGroupRuntimeIndex()

	g_iff_vehicles=g_savedata.iff_vehicles
	g_savedata.iff_dynamic_vehicles=g_savedata.iff_dynamic_vehicles or {}

	if is_world_create then
		createIffSender(0)
		-- If world was just created and game_mode_sjac is false, apply SGAC settings
		if g_savedata.game_mode_sjac == false then
			enableSGAC(0)
		end
	end

	clearSupplies()
	clearFlags()
	generateIffFreqs()

	registerPopup('countdown', 0, 0.6)
	registerPopup('game_time', -0.9, -0.9)
	-- Ready 催促は最初、画面中央に静止して表示する。
	registerPopup('are_you_ready', 0, 0)

	setSettingsToStandby()


	-- WebMapAddonDetectCheck
	local addon_count = server.getAddonCount()
	for addon_index=0,addon_count-1 do
		local addon_data = server.getAddonData(addon_index)
		local addon_name = string.lower(addon_data.name)
		if addon_name == 'webmap' then
			g_has_webmap=true
			announce('Webmap addon detected!', 0)
			break
		end
	end
	if not g_has_webmap then
		announce('Webmap addon not detected. Map display on UI will not work.', 0)
	else
		announce('Webmap addon detected. Map display on UI is enabled.', 0)
		sendWebMapMissileKeepSec()
		sendWebMapBattleArea(true)
	end
	-- OnCreate 時に airports テーブルの x,z が未設定（0）のものを解決する
	resolveAirports()
end

-- Queue a server.command to be executed after a small delay (ticks)
function queueServerCommand(cmd, delay)
	delay = delay or 1
	table.insert(g_pending_server_commands, {cmd=cmd, delay=delay})
end

function onDestroy()
    clearPopups()
    clearVehiclePopups()
    clearCenterInfoPopups()
    clearBoundaryWarningPopups()
    clearSupplies()
    clearFlags()
end

-- ##################### CIWS Target Link begin #####################
-- ===================================================================
-- CIWS Target Link（空母CIWS・登録hostへの目標転送）
--
-- addon API（v1.13.4）に server.setVehicleDial / setVehicleButton は
-- 存在しない。ビークルへの値の書き込みは
--   server.setVehicleKeypad(vehicle_id, keypad_name, value)
-- のみ（repo内 IFF / Nav_X 実績あり）。
--
-- keypad名契約（契約v3: 6本・各1値。SJAC_AirCareer の ciws/CIWS_TEST.xml の custom_name と完全一致）:
--   CIWS_TGT_X : 目標X（世界座標m） -> MC複合ch1
-- 元FCS互換: keypad名と異なり、Zへ高度Y、Yへ水平Zを送る。
--   CIWS_TGT_Z : 目標Y（鉛直m）     -> ch2 -> FCS TGZ
--   CIWS_TGT_Y : 目標Z（水平m）     -> ch3 -> FCS TGY
--   CIWS_VX    : 目標VX（m/s）      -> ch4
--   CIWS_VZ    : 目標VY（鉛直m/s）  -> ch5 -> FCS vZ
--   CIWS_VY    : 目標VZ（水平m/s）  -> ch6 -> FCS vY
-- 独立FOUND信号は廃止。XML側で627のneedleを tgtfound=(gn(1)~=0) に
-- 置換済みであり、ch1（=CIWS_TGT_X）が非0のあいだ発射判定が有効。
-- 目標喪失時は6本すべてへ0を書き tgtfound を無効化する。
--
-- ===================================================================

g_ciws_manual_hosts={} -- {[vehicle_id]={target_vid=}} 手動登録（?mm ciws）。player不要・脅威度ゲートバイパス
g_ciws_keypad_cache={} -- {[vid]={[keypad_name]=value}} 差分書込みキャッシュ
g_ciws_tracks={} -- {[vehicle_id]={x,y,z,vx,vy,vz,vmax,seen_t,hist=}}
g_ciws_link_state={} -- {[vid]={write_timer=,force_timer=,v_baseline=,found_last=}}
g_ciws_debug_hosts={} -- {[vehicle_id]=true} in-game announce only
g_ciws_now=0

local function ciwsRound(value, decimals)
	local m = 10 ^ decimals
	return math.floor(value * m + 0.5) / m
end

-- 差分書込み（g_iff_keypad_cache と同じ社内実績パターン。addon書込みコスト対策）
-- cacheは実際に書いた値だけを保持し、eps未満の変化が積もっても送信漏れにしない。
function writeCiwsKeypad(host_vid, cache, name, value, eps, force)
	if cache[name] == nil or force or math.abs(cache[name] - value) >= eps then
		server.setVehicleKeypad(host_vid, name, value)
		cache[name] = value
	end
end

-- ゲーム内保存版 CIWS_TEST_20261027_232148 の未変更FCSに合わせる。
-- trackは世界X/Y(高度)/Zのまま保ち、送信境界だけでY/Zを交換する。
function writeCiwsTargetKeypads(vid, cache, trk, force)
	writeCiwsKeypad(vid, cache, 'CIWS_TGT_X', ciwsRound(trk.x, 2), 0.01, force)
	writeCiwsKeypad(vid, cache, 'CIWS_TGT_Z', ciwsRound(trk.y, 2), 0.01, force)
	writeCiwsKeypad(vid, cache, 'CIWS_TGT_Y', ciwsRound(trk.z, 2), 0.01, force)
	writeCiwsKeypad(vid, cache, 'CIWS_VX', ciwsRound(trk.vx, 1), 0.1, force)
	writeCiwsKeypad(vid, cache, 'CIWS_VZ', ciwsRound(trk.vy, 1), 0.1, force)
	writeCiwsKeypad(vid, cache, 'CIWS_VY', ciwsRound(trk.vz, 1), 0.1, force)
end



-- 標的プールのトラック更新。速度推定は毎tick差分のEMA(vx等)と、
-- v_baseline tick前のサンプル差分（脅威度vmax用の最大成分速度）の2系統。
function updateCiwsTracks(host, positions, state, now)
	for _, pos in ipairs(positions) do
		local vid = pos.vehicle_id
		if vid ~= host.vid and vid ~= host.exclude_vid
			and (not g_ciws_tracks[vid] or now > g_ciws_tracks[vid].seen_t) then
			local trk = g_ciws_tracks[vid]
			if not trk then
				trk = {x=pos.x, y=pos.h, z=pos.y, vx=0, vy=0, vz=0, vmax=0, seen_t=now, hist={}}
				g_ciws_tracks[vid] = trk
			else
				local dt = (now - trk.seen_t) / 60
				if dt > 0 and dt < 1 then
					local alpha = state.velocity_alpha or 0.25
					-- 初回の差分は速度が0から立ち上がらないよう係数1（2回目の判定を遅らせない）
					if (trk.n or 1) < 2 then alpha = 1 end
					trk.n = (trk.n or 1) + 1
					trk.vx = trk.vx + (((pos.x - trk.x) / dt) - trk.vx) * alpha
					trk.vy = trk.vy + (((pos.h - trk.y) / dt) - trk.vy) * alpha
					trk.vz = trk.vz + (((pos.y - trk.z) / dt) - trk.vz) * alpha
				elseif dt >= 1 then
					-- 観測が途切れた場合は古い速度を引き継がない。
					trk.vx, trk.vy, trk.vz = 0, 0, 0
					trk.n = 1
				end
				trk.x = pos.x
				trk.y = pos.h
				trk.z = pos.y
				trk.seen_t = now
			end
			table.insert(trk.hist, {t=now, x=pos.x, y=pos.h, z=pos.y})
			while #trk.hist > 40 do
				table.remove(trk.hist, 1)
			end
			local old_idx, best_age = nil, -1
			for k = 1, #trk.hist do
				local age = now - trk.hist[k].t
				if age >= state.v_baseline and age > best_age then
					best_age = age
					old_idx = k
				end
			end
			if old_idx then
				local old = trk.hist[old_idx]
				local bdt = (now - old.t) / 60
				if bdt > 0 then
					trk.vmax = math.max(math.abs((pos.x - old.x) / bdt), math.abs((pos.h - old.y) / bdt), math.abs((pos.y - old.z) / bdt))
				end
				for k = 1, old_idx - 1 do
					table.remove(trk.hist, 1)
				end
			end
		end
	end
end
-- onTickの team_vehicle_positions 収集直後に呼ぶ。
function updateCiwsTargetLink(team_vehicle_positions)
	ciwsUpdatePendingSpawns()
	g_ciws_now = g_ciws_now + 1
	local now = g_ciws_now
	ciwsUpdateCarrierDefence(team_vehicle_positions,now)
	updateCiwsManualHosts(team_vehicle_positions, now)
end

-- 手動登録host（?mm ciws）の処理。player不要・脅威度ゲート無し。
-- 目標: target_vid指定時はそれを優先、無指定/喪失時は scan_radius 内の最寄りビークル。
-- keypad 6本配信は契約v3。
function ciwsClearManualKeypads(vid)
	local cache = g_ciws_keypad_cache[vid] or {}
	for _, name in ipairs({'CIWS_TGT_X','CIWS_TGT_Z','CIWS_TGT_Y','CIWS_VX','CIWS_VZ','CIWS_VY'}) do
		writeCiwsKeypad(vid, cache, name, 0, 0, true)
	end
	g_ciws_keypad_cache[vid] = nil
	g_ciws_link_state[vid] = nil
end

function updateCiwsManualHosts(team_vehicle_positions, now)
	local scan_radius = 800
	local interval = 4
	for vid, reg in pairs(g_ciws_manual_hosts) do
		local host_interval=(reg.mode=='threat' or reg.target_vid) and 1 or interval
		local htrans, hok = server.getVehiclePos(vid)
		if not hok then
			-- hostビークル消滅: keypad 0クリアして登録除去
			ciwsClearManualKeypads(vid)
			g_ciws_manual_hosts[vid] = nil
			if g_savedata.ciws_auto_hosts then g_savedata.ciws_auto_hosts[tostring(vid)]=nil end
		else
			local hx, hh, hy = matrix.position(htrans)
			local state = g_ciws_link_state[vid]
			if not state then
				state = {write_timer=interval, force_timer=0, v_baseline=20, found_last=nil}
				g_ciws_link_state[vid] = state
			end
			state.write_timer = state.write_timer + 1
			state.force_timer = state.force_timer + 1
			-- 同値でも1秒ごとに再送し、未ロード中などの書込み失敗から復帰する。
			local force = state.force_timer >= 60
			-- 全teamのビークルをトラック更新（自動hostと共有プール）
			for _, positions in pairs(reg.mode~='threat' and team_vehicle_positions or {}) do
				-- 指定目標は下の直接観測を使い、teamの古い位置との混在を避ける。
				updateCiwsTracks({vid=vid, exclude_vid=reg.target_vid}, positions, state, now)
			end
			-- 明示指定targetはplayer所有で無くても直接pos取得してトラック更新
			local target_available = false
			if reg.target_vid and reg.target_vid ~= vid then
				local ttrans, tok = server.getVehiclePos(reg.target_vid)
				if tok then
					target_available = true
					local tx, th, ty = matrix.position(ttrans)
					updateCiwsTracks({vid=vid}, {{vehicle_id=reg.target_vid, x=tx, h=th, y=ty}}, state, now)
				end
			end
			local write_now = state.write_timer >= host_interval
			if write_now then
				state.write_timer = 0
				if force then state.force_timer = 0 end
			end
			-- 目標選択: 指定target優先、無ければ scan_radius 内最寄り
			local best_trk = nil
			local best_vid = nil
			if target_available then
				best_trk = g_ciws_tracks[reg.target_vid]
				best_vid = reg.target_vid
			end
			if reg.mode=='threat' then
				best_trk,best_vid=ciwsSelectThreat(vid,reg,state,hx,hh,hy,now,team_vehicle_positions)
			end
			if not best_trk and not reg.target_vid and reg.mode~='threat' then
				local best_range2 = scan_radius * scan_radius
				for _, positions in pairs(team_vehicle_positions) do
					for _, pos in ipairs(positions) do
						if pos.vehicle_id ~= vid then
							local trk = g_ciws_tracks[pos.vehicle_id]
							if trk then
								local dx = trk.x - hx
								local dy = trk.y - hh
								local dz = trk.z - hy
								local r2 = dx*dx + dy*dy + dz*dz
								if r2 > 0.25 and r2 < best_range2 then
									best_range2 = r2
									best_trk = trk
									best_vid = pos.vehicle_id
								end
							end
						end
					end
				end
			end
			if write_now then
				local cache = g_ciws_keypad_cache[vid]
				if not cache then
					cache = {}
					g_ciws_keypad_cache[vid] = cache
				end
				if best_trk then
					writeCiwsTargetKeypads(vid, cache, best_trk, force)
					state.found_last = 1
					if g_ciws_debug_hosts[vid] then
						state.dbg_timer = (state.dbg_timer or 0) + host_interval
						if state.dbg_timer >= 60 then
							state.dbg_timer = 0
							local ddx = best_trk.x - hx
							local ddy = best_trk.y - hh
							local ddz = best_trk.z - hy
							local dbg = 'CIWS dbg tgt='..tostring(best_vid)..' dist='..ciwsRound(math.sqrt(ddx*ddx+ddy*ddy+ddz*ddz), 1)
							dbg = dbg..' keypad X='..tostring(cache['CIWS_TGT_X'])..' Z(height)='..tostring(cache['CIWS_TGT_Z'])..' Y(horizontal)='..tostring(cache['CIWS_TGT_Y'])
							dbg = dbg..' VX='..tostring(cache['CIWS_VX'])..' VZ(vertical)='..tostring(cache['CIWS_VZ'])..' VY(horizontal)='..tostring(cache['CIWS_VY'])..' (m/s; original FCS)'
							announce(dbg, -1)
						end
					end
				else
					if state.found_last ~= 0 or force then
						writeCiwsKeypad(vid, cache, 'CIWS_TGT_X', 0, 0, true)
						writeCiwsKeypad(vid, cache, 'CIWS_TGT_Z', 0, 0, true)
						writeCiwsKeypad(vid, cache, 'CIWS_TGT_Y', 0, 0, true)
						writeCiwsKeypad(vid, cache, 'CIWS_VX', 0, 0, true)
						writeCiwsKeypad(vid, cache, 'CIWS_VZ', 0, 0, true)
						writeCiwsKeypad(vid, cache, 'CIWS_VY', 0, 0, true)
						state.found_last = 0
					end
					if g_ciws_debug_hosts[vid] then
						state.dbg_timer = (state.dbg_timer or 0) + host_interval
							if state.dbg_timer >= 60 then
							state.dbg_timer = 0
							announce('CIWS dbg no target (scan_radius='..tostring(scan_radius)..')', -1)
						end
					end
				end
			end
		end
	end
end

-- CIWS threat control begin
-- Embedded before CIWS Target Link end. World axes: X/Z horizontal, Y altitude.
g_ciws_contacts = {}
g_commands = g_commands or {}

function ciwsRememberContact(id, group)
    g_savedata.ciws_contacts = g_savedata.ciws_contacts or {}
    local previous=g_ciws_contacts[id]
    if not previous or previous.group_id~=group then
        ciwsInvalidateFriendlies(true)
        if g_ciws_position_cache.values then g_ciws_position_cache.values[id]=nil end
        for _,runtime in pairs(g_carrier_ciws_runtime) do
            if runtime.observe_at then runtime.observe_at[id]=nil end
        end
    end
    local record = {group_id=group}
    g_ciws_contacts[id] = record
    g_savedata.ciws_contacts[tostring(id)] = record
end

function ciwsForgetContact(id)
    if g_ciws_contacts[id] then ciwsInvalidateFriendlies(true) end
    if g_ciws_position_cache.values then g_ciws_position_cache.values[id]=nil end
    for _,runtime in pairs(g_carrier_ciws_runtime) do
        if runtime.observe_at then runtime.observe_at[id]=nil end
        if runtime.aircraft_seats then runtime.aircraft_seats[id]=nil end
    end
    g_ciws_contacts[id] = nil
    if g_savedata.ciws_contacts then g_savedata.ciws_contacts[tostring(id)] = nil end
    g_ciws_tracks[id] = nil
end

function ciwsThreatRestore()
    for id,record in pairs(g_savedata.ciws_contacts or {}) do
        g_ciws_contacts[tonumber(id)] = record
    end
    for id,config in pairs(g_savedata.ciws_auto_hosts or {}) do
        g_ciws_manual_hosts[tonumber(id)] = config
    end
end

function ciwsEnableAuto(id, radius, miss, speed)
    radius,miss,speed = radius or 4000,miss or 300,speed or 15
    if radius<100 or radius>10000 or miss<1 or miss>1000 or speed<1 or speed>2000 then
        return false,'Invalid limits: radius 100..10000m, miss 1..1000m, speed 1..2000m/s'
    end
    local _,ok = server.getVehiclePos(id)
    if not ok then return false,'CIWS vehicle unavailable' end
    if type(server.getVehicleData)=='function' then
        local data,available=server.getVehicleData(id)
        if available and data then ciwsRememberContact(id,data.group_id) end
    end
    ciwsClearManualKeypads(id)
    local config = {mode='threat',radius=radius,miss=miss,speed=speed}
    g_ciws_manual_hosts[id] = config
    g_savedata.ciws_auto_hosts = g_savedata.ciws_auto_hosts or {}
    g_savedata.ciws_auto_hosts[tostring(id)] = config
    return true,'CIWS auto '..id..': radius='..radius..'m CPA='..miss..'m min speed='..speed..'m/s; MASTER ARM controls firing'
end

-- Saved vehicle is read on each command. CIWS_AD supplies constant MASTER ON.
function ciwsSpawnAtPlayer(peer_id)
    if peer_id<0 then announce('?mc requires an in-game player.',peer_id);return end
    local transform,ok=server.getPlayerPos(peer_id)
    if not ok or not transform then announce('CIWS spawn failed: player position unavailable.',peer_id);return end
    local x,y,z=matrix.position(transform)
    local lx,_,lz=server.getPlayerLookDirection(peer_id)
    if not lx or not lz or lx*lx+lz*lz<0.000001 then lx,lz=transform[9] or 0,transform[11] or 1 end
    local heading=math.atan(lx,lz)
    local spawn=matrix.multiply(matrix.translation(x,y,z),matrix.rotationY(heading))
    local id,success=server.spawnVehicle(spawn,'/CIWS_AD')
    if type(id)~='number' or id<0 or success==false then
        announce('CIWS spawn failed: save CIWS_AD in the game vehicles folder.',peer_id);return
    end
    g_savedata.ciws_spawned=g_savedata.ciws_spawned or {}
    g_savedata.ciws_spawned[tostring(id)]={peer_id=peer_id}
    g_savedata.ciws_pending_spawns=g_savedata.ciws_pending_spawns or {}
    local player=g_players[peer_id]
    g_savedata.ciws_pending_spawns[tostring(id)]={peer_id=peer_id,team=player and player.team,ticks=0}
    announce('CIWS_AD spawned: vehicle '..id..'; enabling auto defence after load.',peer_id)
end

function ciwsForgetSpawned(id)
    local key=tostring(id)
    for _,name in ipairs({'ciws_spawned','ciws_pending_spawns','ciws_auto_hosts'}) do
        if g_savedata[name] then g_savedata[name][key]=nil end
    end
    g_ciws_manual_hosts[id]=nil
    g_ciws_keypad_cache[id]=nil
    g_ciws_link_state[id]=nil
    g_ciws_debug_hosts[id]=nil
end

-- Bulk cleanup only touches vehicles recorded by ?mc. Explicit IDs also support
-- registered CIWS spawned before this registry was introduced.
function ciwsDeleteSpawned(peer_id,explicit_id)
    local spawned=g_savedata.ciws_spawned or {}
    local ids={}
    if explicit_id then
        if not spawned[tostring(explicit_id)] and not g_ciws_manual_hosts[explicit_id] then
            announce('Vehicle '..explicit_id..' is not a tracked or registered CIWS.',peer_id);return
        end
        ids[1]=explicit_id
    else
        for id in pairs(spawned) do ids[#ids+1]=tonumber(id) end
        table.sort(ids)
    end
    local removed,missing,failed=0,0,0
    for _,id in ipairs(ids) do
        local _,exists=server.getVehiclePos(id)
        -- Stop target updates first, including for a vehicle still waiting to load.
        if exists then ciwsClearManualKeypads(id) end
        g_ciws_manual_hosts[id]=nil
        if g_savedata.ciws_pending_spawns then g_savedata.ciws_pending_spawns[tostring(id)]=nil end
        if g_savedata.ciws_auto_hosts then g_savedata.ciws_auto_hosts[tostring(id)]=nil end
        if not exists then
            ciwsForgetSpawned(id);ciwsForgetContact(id);missing=missing+1
		elseif plannedDespawnVehicle(id)==true then
            ciwsForgetSpawned(id);ciwsForgetContact(id);removed=removed+1
        else
            -- Keep a retryable record if native deletion failed.
            spawned[tostring(id)]=spawned[tostring(id)] or {peer_id=peer_id}
            g_savedata.ciws_spawned=spawned
            failed=failed+1
        end
    end
    announce('CIWS cleanup: removed='..removed..' already absent='..missing..' failed='..failed,peer_id)
end

function ciwsUpdatePendingSpawns()
    local pending=g_savedata.ciws_pending_spawns
    if not pending then return end
    for key,request in pairs(pending) do
        request.ticks=(request.ticks or 0)+1
        if request.ticks%4==0 then
            local id=tonumber(key)
            local ready=true
            if type(server.getVehicleSimulating)=='function' then
                local sim,ok=server.getVehicleSimulating(id)
                ready=sim==true and ok~=false
            end
            if ready then
                local ok=ciwsEnableAuto(id)
                if ok then
                    g_ciws_manual_hosts[id].team=request.team
                    announce('CIWS '..id..' auto defence ON (4000m / CPA300m / 15m/s).',request.peer_id)
                    pending[key]=nil
                end
            end
        end
        if pending[key] and request.ticks>=600 then
            announce('CIWS '..key..' auto defence not enabled: load timed out. Retry ?mm ciws_auto '..key,request.peer_id)
            pending[key]=nil
        end
    end
end

-- Constant relative velocity closest-point-of-approach. No vehicle-name heuristics.
function ciwsAssessThreat(host, target, config)
    local dx,dy,dz = target.x-host.x,target.y-host.y,target.z-host.z
    local vx,vy,vz = target.vx-host.vx,target.vy-host.vy,target.vz-host.vz
    local r2 = dx*dx+dy*dy+dz*dz
    local v2 = vx*vx+vy*vy+vz*vz
    local range = math.sqrt(r2)
    if range<1 or range>config.radius or v2<config.speed*config.speed then return nil end
    local dot = dx*vx+dy*vy+dz*vz
    local closing = -dot/range
    if closing<config.speed then return nil end
    local t = -dot/v2
    if t<=0 or t>20 then return nil end
    local miss = math.sqrt(math.max(0,r2-dot*dot/v2))
    if miss>config.miss then return nil end
    return {score=100/((t+0.2)*(1+miss/config.miss)),ttc=t,miss=miss,closing=closing,range=range}
end

-- Already-locked target keeps tracking with looser limits (hysteresis), so it does not drop out at the edge.
function ciwsRelaxedConfig(config)
    return {radius=config.radius, miss=config.miss*1.5, speed=config.speed*0.6}
end

-- Refresh only an assigned target between the slower candidate scans.
function ciwsRefreshTarget(host_id,target_id,state,now)
    local transform,ok=ciwsGetVehiclePos(target_id,now)
    if not ok then return nil end
    local x,y,z=matrix.position(transform)
    updateCiwsTracks({vid=host_id},{{vehicle_id=target_id,x=x,h=y,y=z}},state,now)
    return g_ciws_tracks[target_id]
end

function ciwsSelectThreat(vid, config, state, hx, hh, hz, now, teams)
    -- Direct observations avoid stale team-position caches. 4 ticks is ~67ms.
    state.auto_timer = (state.auto_timer or 0)+1
    if state.auto_timer<4 and state.auto_sample then
        local target=state.auto_target and ciwsRefreshTarget(vid,state.auto_target,state,now)
        if not target then state.auto_target=nil;state.threat=nil end
        return target,state.auto_target
    end
    state.auto_timer=0; state.auto_sample=true; state.velocity_alpha=0.75
    local host = {x=hx,y=hh,z=hz,vx=0,vy=0,vz=0}
    if state.host_sample then
        local dt=(now-state.host_sample.t)/60
        if dt>0 and dt<1 then
            host.vx=(hx-state.host_sample.x)/dt
            host.vy=(hh-state.host_sample.y)/dt
            host.vz=(hz-state.host_sample.z)/dt
        end
    end
    state.host_sample={x=hx,y=hh,z=hz,t=now}
    local group,host_team=nil,config.team
    local contact=g_ciws_contacts[vid]
    if contact then group=contact.group_id end
    local friendly={}
    for name,positions in pairs(teams) do
        for _,pos in ipairs(positions) do if pos.vehicle_id==vid then host_team=name end end
    end
    for _,vehicle in ipairs(g_vehicles) do
        if vehicle.vehicle_id==vid then
            group=vehicle.group_id or group
            host_team=vehicle.player and vehicle.player.team or host_team
        end
    end
    for _,pos in ipairs((host_team and teams[host_team]) or {}) do friendly[pos.vehicle_id]=true end
    for _,vehicle in ipairs(g_vehicles) do
        if host_team and vehicle.player and vehicle.player.team==host_team then friendly[vehicle.vehicle_id]=true end
    end
    addDeadGroupFriendlyVehicles(host_team,friendly)
    local ids={}
    for id in pairs(g_ciws_contacts) do ids[id]=true end
    for _,positions in pairs(teams) do for _,pos in ipairs(positions) do ids[pos.vehicle_id]=true end end
    local best,best_id,best_info
    local missing={}
    for id in pairs(ids) do
        local c=g_ciws_contacts[id]
        if id~=vid and not g_ciws_manual_hosts[id] and not friendly[id]
            and not (group and c and c.group_id==group) then
            local transform,ok=server.getVehiclePos(id)
            if ok then
                local x,y,z=matrix.position(transform)
                if (x-hx)^2+(y-hh)^2+(z-hz)^2<=config.radius^2 then
                    updateCiwsTracks({vid=vid},{{vehicle_id=id,x=x,h=y,y=z}},state,now)
                    local trk=g_ciws_tracks[id]
                    -- Two observations minimum: never infer velocity from spawn position.
                    local cfg=(id==state.auto_target) and ciwsRelaxedConfig(config) or config
                    local info=trk and #trk.hist>=2 and ciwsAssessThreat(host,trk,cfg)
                    if info and (not best_info or info.score>best_info.score or
                        (info.score==best_info.score and id<best_id)) then
                        best,best_id,best_info=trk,id,info
                    end
                end
            else missing[#missing+1]=id end
        end
    end
    for _,id in ipairs(missing) do ciwsForgetContact(id) end
    state.auto_target=best_id; state.threat=best_info
    if best_id~=state.last_announced_target then
        local text='CIWS auto '..vid..': '
        if best_info then
            text=text..'target='..best_id..' TTC='..ciwsRound(best_info.ttc,2)..'s CPA='..
                ciwsRound(best_info.miss,1)..'m closing='..ciwsRound(best_info.closing,1)..'m/s'
        else text=text..'no incoming threat' end
        announce(text,-1)
        state.last_announced_target=best_id
    end
    return best,best_id
end

-- CIWS threat control end

-- Carrier CIWS control begin
-- Generated from V11 platforms and saved CIWS_AD/L/B; outboard support limit with A/B inward correction.
g_carrier_ciws_mounts={
    {id='A',component_id=13,x=-31.75,y=-2.25,z=-156.75,side=-1,forward_degrees=180.0,yaw_min=-125.99999999999999,yaw_max=125.99999999999999,pitch_min=-5.3999999999999995,pitch_max=90.0,muzzle_radius=0.6035533905932737},
    {id='B',component_id=13,x=36.0,y=-2.25,z=-156.75,side=1,forward_degrees=180.0,yaw_min=-125.99999999999999,yaw_max=125.99999999999999,pitch_min=-5.3999999999999995,pitch_max=90.0,muzzle_radius=0.6035533905932737},
    {id='F',component_id=15,x=-42.5,y=-2.25,z=1.25,side=-1,forward_degrees=-90.0,yaw_min=-125.99999999999999,yaw_max=125.99999999999999,pitch_min=-5.3999999999999995,pitch_max=90.0,muzzle_radius=0.6035533905932737},
    {id='D',component_id=14,x=-24.0,y=-2.25,z=112.0,side=-1,forward_degrees=0.0,yaw_min=-125.99999999999999,yaw_max=125.99999999999999,pitch_min=-5.3999999999999995,pitch_max=90.0,muzzle_radius=0.6035533905932737},
    {id='E',component_id=14,x=30.75,y=-2.25,z=95.5,side=1,forward_degrees=0.0,yaw_min=-125.99999999999999,yaw_max=125.99999999999999,pitch_min=-5.3999999999999995,pitch_max=90.0,muzzle_radius=0.6035533905932737},
}

-- Five integrated mounts, coordinated across the three carrier vehicle IDs.
g_carrier_ciws_runtime={}

-- Position snapshots are shared by all CIWS and player-root collection in one tick.
-- Do not seed from old team positions: tracking velocity requires fresh samples.
g_ciws_position_cache={}
function ciwsGetVehiclePos(id,now)
    now=now or g_ciws_now
    if g_ciws_position_cache.tick~=now then g_ciws_position_cache={tick=now,values={}} end
    local cache=g_ciws_position_cache.values
    local value=cache[id]
    if not value then
        local transform,ok=server.getVehiclePos(id)
        value={transform=transform,ok=ok};cache[id]=value
    end
    return value.transform,value.ok
end

-- At <=1000m/s relative speed every tier is observed before reaching the 5km
-- fast-scan boundary. 4km remains the engagement search range (1km reserve).
function ciwsCarrierObservationInterval(distance)
    if distance<=5000 then return 4 end
    if distance<=8000 then return 32 end
    if distance<=16000 then return 120 end
    if distance<=32000 then return 300 end
    return 600
end

g_ciws_friend_generation=0
g_ciws_owner_generation=0
g_ciws_friend_index=nil
g_ciws_friend_cache={}
function ciwsInvalidateFriendlies(contact_only)
    if not contact_only then g_ciws_owner_generation=g_ciws_owner_generation+1 end
    g_ciws_friend_generation=g_ciws_friend_generation+1
    g_ciws_friend_index=nil;g_ciws_friend_cache={}
end

-- Build the large contact/group index only after membership or contact events.
function ciwsCarrierFriendIndex()
    if g_ciws_friend_index then return g_ciws_friend_index end
    local index={vehicle_groups={},members={},owned={}}
    for id,contact in pairs(g_ciws_contacts) do index.vehicle_groups[id]=contact.group_id end
    for _,vehicle in ipairs(g_vehicles) do
        if vehicle.group_id then index.vehicle_groups[vehicle.vehicle_id]=vehicle.group_id end
        local team=vehicle.player and vehicle.player.team
        if team then
            index.owned[team]=index.owned[team] or {}
            index.owned[team][vehicle.vehicle_id]=true
        end
    end
    for _,record in pairs(g_dead_groups or {}) do
        if not record.finish_pending then
            for id in pairs(record.vehicle_ids or {}) do
                local vehicle_id=tonumber(id) or id
                local contact=g_ciws_contacts[vehicle_id]
                if not contact or deadGroupKey(contact.group_id)==deadGroupKey(record.group_id) then
                    index.vehicle_groups[vehicle_id]=record.group_id
                end
            end
        end
    end
    for id,group in pairs(index.vehicle_groups) do
        index.members[group]=index.members[group] or {}
        index.members[group][#index.members[group]+1]=id
    end
    g_ciws_friend_index=index
    return index
end


function ciwsCarrierWrite(vid,mount,target,cache,force)
    local values=target and {target.x,target.y,target.z,target.vx,target.vy,target.vz} or {0,0,0,0,0,0}
    local suffix={'TGT_X','TGT_Z','TGT_Y','VX','VZ','VY'}
    for i,name in ipairs(suffix) do
        writeCiwsKeypad(vid,cache,'CIWS_'..mount.id..'_'..name,ciwsRound(values[i],i<=3 and 2 or 1),i<=3 and .01 or .1,force)
    end
end

function ciwsStopCarrier(state)
    if not state.ciws_components then return end
    for _,mount in ipairs(g_carrier_ciws_mounts) do
        local id=state.ciws_components[tostring(mount.component_id)]
        if id and type(server.setVehicleKeypad)=='function' then
            local _,exists=server.getVehiclePos(id)
            if exists then ciwsCarrierWrite(id,mount,nil,{},true) end
        end
    end
    state.ciws_enabled=false
    state.ciws_assignments={}
    state.ciws_assisting={}
    state.ciws_normal_active=0
    local anchor=state.ciws_components['13']
    if anchor then g_carrier_ciws_runtime[anchor]=nil end
end

function ciwsSetCarrierDefence(peer_id,mode,owner)
    if mode~='on' and mode~='off' then announce('Usage: ?mm carrier_ciws on|off [RED|BLUE|MANUAL]',peer_id);return end
    if owner and owner~='RED' and owner~='BLUE' and owner~='MANUAL' then announce('Owner must be RED, BLUE or MANUAL.',peer_id);return end
    local count=0
    for label,state in pairs(getAircraftCarrierStates()) do
        if (not owner or label==owner) and state.ciws_components and #state.vehicle_ids>0 then
            ciwsStopCarrier(state)
            -- A sunk carrier stays silent; the request applies when its HP is restored.
            if state.destroyed then state.ciws_resume=mode=='on' else state.ciws_enabled=mode=='on' end
            count=count+1
        end
    end
    announce('Carrier CIWS '..mode..': '..count..' carrier(s).',peer_id)
end

-- Maximum distinct-target assignment for <=5 mounts. DP masks enforce one
-- primary target per mount and one primary mount per target before reinforcement.
function ciwsAssignCarrierTargets(mounts,targets,eligible,previous,assist_eligible)
    local dp={[0]={value=0,assign={}}}
    for _,target in ipairs(targets) do
        local next_dp={}
        for mask,entry in pairs(dp) do next_dp[mask]=entry end
        for mask,entry in pairs(dp) do
            for i,mount in ipairs(mounts) do
                local bit=1<<(i-1)
                local quality=eligible(mount,target)
                if mask&bit==0 and quality then
                    local stick=previous and previous[mount.id]==target.id and 1.08 or 1
                    local value=entry.value+target.info.score*quality*stick
                    local new_mask=mask|bit
                    if not next_dp[new_mask] or value>next_dp[new_mask].value then
                        local assignment={}
                        for k,v in pairs(entry.assign) do assignment[k]=v end
                        assignment[mount.id]=target
                        next_dp[new_mask]={value=value,assign=assignment}
                    end
                end
            end
        end
        dp=next_dp
    end
    local chosen,count,value={},-1,-1
    for mask,entry in pairs(dp) do
        local n=0
        for i=1,#mounts do if mask&(1<<(i-1))~=0 then n=n+1 end end
        if n>count or (n==count and entry.value>value) then chosen,count,value=entry.assign,n,entry.value end
    end
    local assigned={}
    for _,target in pairs(chosen) do assigned[target.id]=(assigned[target.id] or 0)+1 end
    -- Spare mounts reinforce reachable threats, penalizing existing concentration.
    for _,mount in ipairs(mounts) do
        if not chosen[mount.id] then
            local best,best_value
            for _,target in ipairs(targets) do
                local quality=eligible(mount,target)
                if quality then
                    local score=target.info.score*quality/(1+(assigned[target.id] or 0))
                    if not best_value or score>best_value then best,best_value=target,score end
                end
            end
            if best then chosen[mount.id]=best;assigned[best.id]=(assigned[best.id] or 0)+1 end
        end
    end
    if assist_eligible then
        for _,mount in ipairs(mounts) do
            if not chosen[mount.id] then
                local best,best_value
                for _,target in ipairs(targets) do
                    local quality=assist_eligible(mount,target)
                    if quality and ciwsCarrierSupportReady(mounts,target,chosen,eligible) then
                        local score=target.info.score*quality/(1+(assigned[target.id] or 0))
                        if not best_value or score>best_value then best,best_value=target,score end
                    end
                end
                if best then
                    chosen[mount.id]={id=best.id,track=best.track,info=best.info,assist=true}
                    assigned[best.id]=(assigned[best.id] or 0)+1
                end
            end
        end
    end
    return chosen
end

function ciwsCarrierSupportReady(mounts,target,assigned,eligible)
    local capable=0
    for _,m in ipairs(mounts) do
        if eligible(m,target) then
            capable=capable+1
            local engaged=assigned[m.id]
            if not engaged or engaged.assist or not eligible(m,engaged) then return false end
        end
    end
    return capable>0
end

-- Normal firing: own-side outward 150-degree sector, down to 5 degrees below the
-- horizon (hardware stop -5.4) so sea-skimmers below the ~18 m mount height qualify.
-- Outboard low shots meet only water: the hull mesh has no collision.
-- Support: four {relative inboard bearing, minimum elevation} points per gun.
-- Linear interpolation deliberately approximates the deck/island silhouette.
-- These are angle masks, not sampled rays or collision boxes.
g_carrier_ciws_half_arc=75
g_carrier_ciws_min_elevation=-5
g_carrier_ciws_support_profiles={
    A={{-90,15},{-67,45},{-29,45},{90,15}},
    B={{-90,15},{60,55},{85,55},{90,15}},
    F={{-90,30},{38,35},{68,35},{90,30}},
    D={{-90,35},{67,35},{85,35},{90,35}},
    E={{-90,30},{-85,30},{-80,30},{90,30}},
}

function ciwsCarrierSupportElevation(spec,bearing)
    local points=g_carrier_ciws_support_profiles[spec.id]
    if not points then return nil end
    local angle=(bearing+spec.side*90+180)%360-180
    if angle<points[1][1] or angle>points[4][1] then return nil end
    for i=2,4 do
        local left,right=points[i-1],points[i]
        if angle<=right[1] then
            return left[2]+(right[2]-left[2])*(angle-left[1])/(right[1]-left[1])
        end
    end
end

function ciwsCarrierEligibility(m,target,base,assist)
    local spec=m.spec or m
    local dx,dy,dz=target.track.x-base[13],target.track.y-base[14],target.track.z-base[15]
    local tx=dx*base[1]+dy*base[2]+dz*base[3]
    local ty=dx*base[5]+dy*base[6]+dz*base[7]
    local tz=dx*base[9]+dy*base[10]+dz*base[11]
    if tx*spec.side==0 then return nil end
    local opposite=tx*spec.side<0
    if opposite~=(assist==true) then return nil end
    local x,z=tx-spec.x,tz-spec.z
    local horizontal=math.sqrt(x*x+z*z)
    if horizontal<.1 then return nil end
    local bearing=math.deg(math.atan(x,z))
    local minimum=g_carrier_ciws_min_elevation
    if assist then
        minimum=ciwsCarrierSupportElevation(spec,bearing)
        if not minimum then return nil end
    else
        local outward=(bearing-spec.side*90+180)%360-180
        if math.abs(outward)>g_carrier_ciws_half_arc then return nil end
    end
    local angle=(bearing-spec.forward_degrees+180)%360-180
    if angle<spec.yaw_min+.5 or angle>spec.yaw_max-.5 then return nil end
    local elevation=math.deg(math.atan(ty-spec.y,horizontal))
    if elevation<math.max(spec.pitch_min,minimum) or elevation>spec.pitch_max then return nil end
    return 1/(1+horizontal/4000)
end

table.insert(g_commands,{name='carrier_ciws',admin=true,
    desc='Integrated carrier CIWS: ?mm carrier_ciws on|off [RED|BLUE|MANUAL]',
    action=function(peer_id,is_admin,is_auth,mode,owner) ciwsSetCarrierDefence(peer_id,mode,owner) end,
    args={{name='mode',type='string',require=true},{name='owner',type='string',require=false}}})

-- Team root membership is small; compare IDs, never their changing coordinates.
-- Event invalidation rebuilds registered owners/groups; flag swaps select a new team.
function ciwsCarrierFriendlyVehicles(team,teams)
    if not team then return {} end
    local index=ciwsCarrierFriendIndex()
    local seeds={}
    for _,position in ipairs(teams[team] or {}) do
        if position.vehicle_id and position.vehicle_id>=0 then seeds[position.vehicle_id]=true end
    end
    local cached=g_ciws_friend_cache[team]
    local same=cached~=nil
    if same then
        for id in pairs(seeds) do if not cached.seeds[id] then same=false;break end end
        if same then for id in pairs(cached.seeds) do if not seeds[id] then same=false;break end end end
    end
    if same then return cached.friendly end
    local friendly,groups={},{}
    local function add(id)
        if not id or id<0 then return end
        friendly[id]=true
        local group=index.vehicle_groups[id]
        if group then groups[group]=true end
    end
    for id in pairs(seeds) do add(id) end
    for id in pairs(index.owned[team] or {}) do add(id) end
    for group in pairs(groups) do
        for _,id in ipairs(index.members[group] or {}) do friendly[id]=true end
    end
    addDeadGroupFriendlyVehicles(team,friendly)
    g_ciws_friend_cache[team]={seeds=seeds,friendly=friendly}
    return friendly
end

-- Secondary aircraft engagement is deliberately conservative. These projectile
-- constants match Weapon Type 1 in the five integrated, saved CIWS FCS units.
g_carrier_aircraft_limits={range=650,max_time=1.0,max_error=6,min_height=8,
    min_speed=20,max_speed=200,muzzle_speed=1600,drag=1.5,life=2}

-- Linked enemy roots qualify directly. Nearby unregistered contacts additionally
-- need a seat before they can qualify; flight and ballistic checks still apply.
function ciwsCarrierAircraftCandidates(team,teams)
    local ids={}
    if not team then return ids end
    for name,positions in pairs(teams) do
        if name~=team and name~='Standby' then
            for _,position in ipairs(positions) do ids[position.vehicle_id]=true end
        end
    end
    for _,vehicle in ipairs(g_vehicles) do
        local owner=vehicle.player and vehicle.player.team
        if owner and owner~=team and owner~='Standby' and vehicle.alive~=false then ids[vehicle.vehicle_id]=true end
    end
    return ids
end

-- Unknown-team aircraft may have no Matchmaker registration. Inspect seats
-- only for nearby, non-friendly contacts; cache component queries for five seconds.
function ciwsCarrierHasAircraftSeat(id,runtime,now)
    runtime.aircraft_seats=runtime.aircraft_seats or {}
    local cached=runtime.aircraft_seats[id]
    if cached and now<cached.expires then return cached.has_seat,cached.reason end
    local data,ok
    if type(server.getVehicleComponents)=='function' then data,ok=server.getVehicleComponents(id) end
    local seats=ok and data and data.components and data.components.seats
    local has_seat=type(seats)=='table' and next(seats)~=nil
    local reason=has_seat and 'unregistered crewed aircraft' or (seats and 'no aircraft seat' or 'aircraft seat data unavailable')
    runtime.aircraft_seats[id]={has_seat=has_seat,reason=reason,expires=now+(ok and 300 or 30)}
    return has_seat,reason
end

function ciwsCarrierAircraftShot(host,track,deck_y)
    local cfg=g_carrier_aircraft_limits
    if track.y<deck_y+cfg.min_height then return nil,string.format('height %.1fm < %.1fm',track.y-deck_y,cfg.min_height) end
    local speed=math.sqrt(track.vx^2+track.vy^2+track.vz^2)
    if speed<cfg.min_speed or speed>cfg.max_speed then return nil,string.format('speed %.1fm/s outside %.0f..%.0f',speed,cfg.min_speed,cfg.max_speed) end
    local dx,dy,dz=track.x-host.x,track.y-host.y,track.z-host.z
    local range=math.sqrt(dx*dx+dy*dy+dz*dz)
    if range<1 or range>cfg.range then return nil,string.format('range %.1fm > %.0fm',range,cfg.range) end
    -- Compare two independent ~0.1s velocity windows, avoiding noisy one-tick
    -- acceleration. Need history and reject old/discontinuous observations.
    local hist=track.hist or {};local newest=hist[#hist];local middle,old
    if not newest then return nil,'no history' end
    for i=#hist-1,1,-1 do
        local sample=hist[i]
        if not middle and newest.t-sample.t>=6 then middle=sample
        elseif middle and middle.t-sample.t>=6 then old=sample;break end
    end
    if not old or newest.t-middle.t>18 or middle.t-old.t>18 then return nil,'insufficient/discontinuous history' end
    local dt1,dt0=(newest.t-middle.t)/60,(middle.t-old.t)/60
    local ax,ay,az,velocity_error=0,0,0,0
    local accel={}
    for _,axis in ipairs({'x','y','z'}) do
        local v1=(newest[axis]-middle[axis])/dt1
        local v0=(middle[axis]-old[axis])/dt0
        accel[#accel+1]=(v1-v0)/((dt1+dt0)/2)
        velocity_error=velocity_error+(track['v'..axis]-v1)^2
    end
    ax,ay,az=accel[1],accel[2],accel[3]
    local acceleration=math.sqrt(ax*ax+ay*ay+az*az)
    local vx,vy,vz=track.vx-(host.vx or 0),track.vy-(host.vy or 0),track.vz-(host.vz or 0)
    local time=range/cfg.muzzle_speed;local converged=false
    for _=1,12 do
        local drop=30/cfg.drag*(time-(1-math.exp(-cfg.drag*time))/cfg.drag)
        local x,y,z=dx+vx*time,dy+vy*time+drop,dz+vz*time
        local required=math.sqrt(x*x+y*y+z*z)
        local fraction=1-cfg.drag*required/cfg.muzzle_speed
        if fraction<=0 then return nil,'beyond projectile reach' end
        local next_time=-math.log(fraction)/cfg.drag
        if next_time>cfg.max_time or next_time>cfg.life then return nil,string.format('flight %.2fs > %.2fs',next_time,cfg.max_time) end
        if math.abs(next_time-time)<.001 then time=next_time;converged=true;break end
        time=next_time
    end
    if not converged then return nil,'ballistic iteration not converged' end
    -- 2m allowance plus maneuver/velocity uncertainty over flight + ~67ms scan.
    local horizon=time+4/60
    local uncertainty=2+.5*acceleration*horizon^2+math.sqrt(velocity_error)*horizon
    if uncertainty>cfg.max_error then return nil,string.format('predicted error %.1fm > %.1fm',uncertainty,cfg.max_error) end
    local transverse=math.sqrt(math.max(0,(vx*vx+vy*vy+vz*vz)-((dx*vx+dy*vy+dz*vz)/range)^2))
    if math.deg(transverse/range)>90 then return nil,'angular rate > 90deg/s' end
    return {score=1/((1+range/300)*(1+uncertainty)),flight_time=time,error=uncertainty,
        track={x=track.x+track.vx*time,y=track.y+track.vy*time,z=track.z+track.vz*time}}
end

function ciwsUpdateCarrierDefence(teams,now)
    if not g_savedata.aircraft_carrier then return end
    local states=getAircraftCarrierStates()
    local excluded={}
    for _,state in pairs(states) do for _,id in ipairs(state.vehicle_ids) do excluded[id]=true end end
    for _,flag in pairs(g_savedata.flag_vehicles or {}) do if flag.vehicle_id then excluded[flag.vehicle_id]=true end end
    for label,state in pairs(states) do
        if state.ciws_enabled and state.ciws_components then
            local anchor=state.ciws_components['13']
            local transform,ok
            if anchor then transform,ok=ciwsGetVehiclePos(anchor,now) end
            if ok and g_aircraft_carrier_loaded[anchor] then
                local base=matrix.multiply(transform,matrix.translation(0,0,112.25))
                local hx,hy,hz=matrix.position(base)
                local runtime=g_carrier_ciws_runtime[anchor] or {mounts={},velocity_alpha=.75,v_baseline=20}
                g_carrier_ciws_runtime[anchor]=runtime
                local host={x=hx,y=hy,z=hz,vx=0,vy=0,vz=0}
                if runtime.previous then
                    local dt=(now-runtime.previous.t)/60
                    if dt>0 and dt<1 then
                        host.vx=(hx-runtime.previous.x)/dt;host.vy=(hy-runtime.previous.y)/dt;host.vz=(hz-runtime.previous.z)/dt
                    end
                end
                -- A new/teleported reference section must rediscover every contact now.
                if not runtime.previous or (hx-runtime.previous.x)^2+(hy-runtime.previous.y)^2+(hz-runtime.previous.z)^2>100^2 then
                    runtime.observe_at={}
                end
                runtime.observe_at=runtime.observe_at or {}
                runtime.previous={x=hx,y=hy,z=hz,t=now}
                local team=label~='MANUAL' and label or state.ciws_team
                local friendly=ciwsCarrierFriendlyVehicles(team,teams)
                local select_now=now%4==0 or not runtime.selected or runtime.team~=team
                if runtime.owner_generation~=g_ciws_owner_generation or runtime.team~=team then
                    runtime.observe_at={};runtime.owner_generation=g_ciws_owner_generation
                end
                runtime.team=team
                local targets=runtime.candidates or {}
                if select_now then
                    local ids={}
                    for id in pairs(g_ciws_contacts) do ids[id]=true end
                    for _,ps in pairs(teams) do for _,p in ipairs(ps) do ids[p.vehicle_id]=true end end
                    targets={}
                    state.ciws_diagnostics={}
                    local aircraft={}
                    local aircraft_ids=ciwsCarrierAircraftCandidates(team,teams)
                    for id in pairs(runtime.aircraft_seats or {}) do
                        if not g_ciws_contacts[id] then runtime.aircraft_seats[id]=nil end
                    end
                    for id in pairs(ids) do
                        if not excluded[id] and not friendly[id] and not g_ciws_manual_hosts[id]
                            and now>=(runtime.observe_at[id] or 0) then
                            local t,exists=ciwsGetVehiclePos(id,now)
                            if exists then
                                local x,y,z=matrix.position(t)
                                local distance=math.sqrt((x-hx)^2+(y-hy)^2+(z-hz)^2)
                                runtime.observe_at[id]=now+ciwsCarrierObservationInterval(distance)
                                if distance<=4000 then
                                    updateCiwsTracks({vid=-1},{{vehicle_id=id,x=x,h=y,y=z}},runtime,now)
                                    local trk=g_ciws_tracks[id]
                                    local info=#trk.hist>=2 and ciwsAssessThreat(host,trk,{radius=4000,miss=300,speed=15})
                                    if info then targets[#targets+1]={id=id,track=trk,info=info}
                                    else
                                        local known=aircraft_ids[id]
                                        local near=(x-hx)^2+(y-hy)^2+(z-hz)^2<=g_carrier_aircraft_limits.range^2
                                        local crewed,seat_reason
                                        if not known and near then crewed,seat_reason=ciwsCarrierHasAircraftSeat(id,runtime,now) end
                                        if known or crewed then
                                            local shot,reason=ciwsCarrierAircraftShot(host,trk,hy)
                                            state.ciws_diagnostics['target '..id]=reason or (known and 'registered aircraft accepted' or 'unregistered aircraft accepted')
                                            if shot then aircraft[#aircraft+1]={id=id,track=trk,info=shot} end
                                        elseif near then state.ciws_diagnostics['target '..id]=seat_reason end
                                    end
                                end
                            else
                                runtime.observe_at[id]=now+60
                            end
                        end
                    end
                    runtime.aircraft_mode=#targets==0
                    state.ciws_target_mode=runtime.aircraft_mode and 'AIRCRAFT' or 'INCOMING'
                    if runtime.aircraft_mode then targets=aircraft end
                    table.sort(targets,function(a,b) return a.info.score>b.info.score or (a.info.score==b.info.score and a.id<b.id) end)
                    while #targets>20 do table.remove(targets) end
                    runtime.candidates=targets
                end
                local mounts={}
                for _,mount in ipairs(g_carrier_ciws_mounts) do
                    local id=state.ciws_components[tostring(mount.component_id)]
                    if id and g_aircraft_carrier_loaded[id] then
                        local _,exists=ciwsGetVehiclePos(id,now)
                        if exists then
                            local m={id=mount.id,side=mount.side,vehicle_id=id,spec=mount}
                            m.x,m.y,m.z=matrix.position(matrix.multiply(base,matrix.translation(mount.x,mount.y,mount.z)))
                            mounts[#mounts+1]=m
                        end
                    end
                end
                -- DP revisits edges; geometry must run only once per mount/target/tick.
                local quality_cache={}
                local function quality(m,t,assist)
                    if friendly[t.id] or excluded[t.id] or g_ciws_manual_hosts[t.id] then return nil end
                    local key=m.id..':'..t.id..':'..tostring(assist)
                    if quality_cache[key]==nil then
                        local value=ciwsCarrierEligibility(m,t,base,assist)
                        if value and runtime.aircraft_mode then
                            local shot,reason=ciwsCarrierAircraftShot({x=m.x,y=m.y,z=m.z,vx=host.vx,vy=host.vy,vz=host.vz},t.track,hy)
                            value=shot and ciwsCarrierEligibility(m,{track=shot.track},base,assist)
                            state.ciws_diagnostics=state.ciws_diagnostics or {}
                            state.ciws_diagnostics['mount '..m.id..' target '..t.id]=reason or (value and 'aircraft accepted' or 'predicted position outside firing sector')
                        end
                        quality_cache[key]=value or false
                    end
                    return quality_cache[key] or nil
                end
                local function eligible(m,t) return quality(m,t,false) end
                local function assist_eligible(m,t) return quality(m,t,true) end
                local assigned={}
                if select_now then
                    assigned=ciwsAssignCarrierTargets(mounts,targets,eligible,state.ciws_assignments,assist_eligible)
                    runtime.selected={}
                    runtime.assist_slots={}
                    state.ciws_assignments={}
                    for slot,t in pairs(assigned) do runtime.selected[slot]=t.id;runtime.assist_slots[slot]=t.assist;state.ciws_assignments[slot]=t.id end
                else
                    -- Deduplicate shared targets: several mounts may reinforce one missile.
                    local refreshed={}
                    for _,m in ipairs(mounts) do
                        local id=runtime.selected[m.id]
                        if id and (friendly[id] or excluded[id] or g_ciws_manual_hosts[id]) then
                            runtime.selected[m.id]=nil;state.ciws_assignments[m.id]=nil
                            if runtime.assist_slots then runtime.assist_slots[m.id]=nil end
                        elseif id then
                            if refreshed[id]==nil then refreshed[id]=ciwsRefreshTarget(-1,id,runtime,now) or false end
                            if refreshed[id] then assigned[m.id]={id=id,track=refreshed[id],assist=runtime.assist_slots and runtime.assist_slots[m.id]}
                            else runtime.selected[m.id]=nil;state.ciws_assignments[m.id]=nil end
                        end
                    end
                end
                local normal_active=0
                for _,m in ipairs(mounts) do
                    local t=assigned[m.id]
                    if t and not t.assist and eligible(m,t) then normal_active=normal_active+1 end
                end
                state.ciws_normal_active=normal_active
                state.ciws_assisting={}
                for _,m in ipairs(mounts) do
                    local cache=runtime.mounts[m.id] or {};runtime.mounts[m.id]=cache
                    local force=not cache.sent_at or now-cache.sent_at>=60
                    local target=assigned[m.id]
                    if target then
                        if target.assist then
                            if not ciwsCarrierSupportReady(mounts,target,assigned,eligible) or not assist_eligible(m,target) then target=nil
                            else state.ciws_assisting[m.id]=target.id end
                        elseif not eligible(m,target) then target=nil end
                    end
                    if not target then
                        runtime.selected[m.id]=nil;state.ciws_assignments[m.id]=nil
                        if runtime.assist_slots then runtime.assist_slots[m.id]=nil end
                    end
                    ciwsCarrierWrite(m.vehicle_id,m,target and target.track,cache,force)
                    if force then cache.sent_at=now end
                end
            elseif anchor and g_carrier_ciws_runtime[anchor] and g_carrier_ciws_runtime[anchor].previous then
                -- Loss of the reference section must not leave the other sections firing.
                ciwsStopCarrier(state)
            end
        end
    end
end

-- Carrier CIWS control end

-- ##################### CIWS Target Link end #######################



function processQueuedServerCommands()
	for i=#g_pending_server_commands,1,-1 do
		local entry=g_pending_server_commands[i]
		entry.delay=entry.delay-1
		if entry.delay<=0 then
			server.command(entry.cmd)
			table.remove(g_pending_server_commands,i)
		end
	end
end

function onTick()
	g_game_tick_serial=(g_game_tick_serial or 0)+1
	checkpointDeadGroupClock()
	updateWebMapMissileKeepSync()
	updateCarrierMissileCleanup()
	updateAircraftCarrierSpawnCheck()
	updateAircraftCarrierHp()
	processPendingVehicleDespawns()
	processPendingExplicitDespawns()
	processPendingFinishedDeadGroups()
	updateWebMapRestoreLinks()
	updatePendingKillLogs()
	updatePendingCenterFlagSpawns()
	if g_iff_layout_dirty then updateIffLayout() end

	-- Process delayed server commands after any planned cleanup they precede.
	processQueuedServerCommands()

	if g_ui_reset_requested then
		g_ui_reset_requested=false
		renewUiIds()
	end

	for i=#g_vehicles,1,-1 do
		updateVehicle(g_vehicles[i])
	end
	updateDestroyPopups()

	if g_in_countdown then
		if g_timer>0 then
			local sec=g_timer//60
			g_timer=g_timer-1
			g_countdown_text=string.format('Start in\n%.0f', sec)
			setPopup('countdown', true, string.format('Start in\n%.0f', sec))
		elseif #g_pending_center_flag_spawns>0 then
			setPopup('countdown', true, 'Waiting for flag placement...')
		else
			startGame()
			local sec=g_timer//60
			local time_text=string.format('%02.f:%02.f left.', sec//60,sec%60)
			notify('Game Start', time_text, 9, -1)
		end
	end
	if g_in_game then
		if g_pause then
		elseif g_timer>0 then
			local sec=g_timer//60
			g_timer=g_timer-1
			local time_text=string.format('%02.f:%02.f', sec//60,sec%60)
			setPopup('game_time', true, time_text)
			--
			if (g_timer == 5*60*60) then
				--試合時間残り5分です。ビークルを全体表示します
				announce("Game time remaining 5 minutes. All vehicles will be displayed on the map.", -1)
				server.setGameSetting('show_name_plates', true)
				updatePlayerMapObject()
			end


			if g_timer>0 and g_timer%g_remind_interval==0 then
				server.notify(-1, 'Time Reminder', time_text..' left.', 1)
			end
			updateShrinkingCenterFlagRadius()
		else
			finishGame(false)
			notify('Game End', 'TimeUp!', 9, -1)
		end
	end

	if g_finish_dirty then
		g_finish_dirty=false
		checkFinish()
	end
	if shouldUpdateDeadGroups() then updateDeadGroups() end

	if g_team_status_dirty then
		g_team_status_dirty=false
		updateTeamStatus()
	end

	if g_player_status_dirty then
		g_player_status_dirty=false
		updatePlayerStatus()
		updatePlayerMapObject()
	end

	updateCenterInfoPopups()
	updateCenterBoundaryExplosions()
	updateBoundaryWarningPopups()
	updatePopups()
	updateReadyReminderPopups()

	-- チームビークル座標の収集（毎tick）
	local team_vehicle_positions={}
	for peer_id,player in pairs(g_players) do
		if player.alive and player.vehicle_id>=0 then
			local team=player.team
			if not team_vehicle_positions[team] then
				team_vehicle_positions[team]={}
			end
			if #team_vehicle_positions[team]<10 then
				local vehicle_trans,is_success=ciwsGetVehiclePos(player.vehicle_id,g_ciws_now+1)
				if is_success then
					local x,h,y=matrix.position(vehicle_trans)
					table.insert(team_vehicle_positions[team],{vehicle_id=player.vehicle_id,x=x,h=h,y=y})
				end
			end
		end
	end


	-- 空母CIWSなどの目標更新
	updateCiwsTargetLink(team_vehicle_positions)
	-- 名前トークン送受信（毎tick）
	for _,positions in pairs(team_vehicle_positions) do
		for _,pos in ipairs(positions) do
			local vid=pos.vehicle_id
			local name_token=NAME_PAD
			local tx=g_name_tx[vid]
			if tx then
				name_token=tx.tokens[tx.idx] or NAME_PAD
				tx.idx=tx.idx+1
			end
			local f1,f2=encodeCoords(pos.x,pos.h,pos.y,name_token)
			pos.f1,pos.f2=f1,f2
			local ok,dx,dh,dy,dt=decodeCoords(f1,f2)
			if ok then
				pos.dx,pos.dh,pos.dy=dx,dh,dy
				local rx=g_name_rx[vid]
				if not rx then rx={state='idle',buf={}} g_name_rx[vid]=rx end
				if dt==NAME_START then
					rx.state='recv'
					rx.buf={}
				elseif dt==NAME_END then
					if rx.state=='recv' then
						g_decoded_names[vid]=table.concat(rx.buf)
					end
					rx.state='idle'
				elseif dt~=NAME_PAD and rx.state=='recv' then
					local ch=tokenToNameChar(dt)
					if ch then rx.buf[#rx.buf+1]=ch end
				end
			end
		end
	end

	-- IFF キーパッド更新（毎tick）
	local all_iff_vehicles=getAllIffVehicleIds()
	if #all_iff_vehicles>0 then
		-- 送信すべき値をまとめて計算（encodeCoords は1回のみ）
		local iff_writes={}  -- {{key, value}, ...}
		for team_idx,team_name in ipairs(g_default_teams) do
			if team_idx>3 then break end
			local base=(team_idx-1)*100
			local positions=team_vehicle_positions[team_name] or {}
			local count=0
			for i=1,math.min(#positions,10) do
				local pos=positions[i]
				local f1,f2=pos.f1,pos.f2
				if not f1 then
					f1,f2=encodeCoords(pos.x,pos.h,pos.y)
					pos.f1,pos.f2=f1,f2
				end
				count=count+1
				iff_writes[tostring(base+count)]=f1
				count=count+1
				iff_writes[tostring(base+count)]=f2
			end
			for slot=count+1,20 do
				iff_writes[tostring(base+slot)]=0
			end
			iff_writes['mm_iff_freq_'..team_idx]=g_iff_freq[team_idx]
		end
		-- 差分のみ全 IFF ビークルに書き込み
		for _,iff_vid in ipairs(all_iff_vehicles) do
			for k,v in pairs(iff_writes) do
				if g_iff_keypad_cache[k]~=v then
					server.setVehicleKeypad(iff_vid,k,v)
				end
			end
		end
		-- キャッシュ更新（最後に1回）
		for k,v in pairs(iff_writes) do
			g_iff_keypad_cache[k]=v
		end
	end
	-- プレイヤービークルに周波数書込み（差分変化時 or 600tick毎に強制再送）
	for _,player in pairs(g_players) do
		if player.alive and player.vehicle_id>=0 then
			for team_idx,team_name in ipairs(g_default_teams) do
				if team_name==player.team and team_idx<=3 then
					local freq=g_iff_freq[team_idx]
					local ck='player_freq_'..player.vehicle_id
					if g_iff_keypad_cache[ck]~=freq or g_freq_force_timer==0 then
						server.setVehicleKeypad(player.vehicle_id,'mm_iff_freq',freq)
						g_iff_keypad_cache[ck]=freq
					end
					break
				end
			end
		end
	end
	g_freq_force_timer=g_freq_force_timer+1
	if g_freq_force_timer>=600 then g_freq_force_timer=0 end

	-- ready催促（20秒ごと、ゲーム開始前のみ）
	g_ready_remind_timer=g_ready_remind_timer+1
	if g_ready_remind_timer>=1200 then
		g_ready_remind_timer=0
		if isReadyReminderEligible() then
			-- 両チーム合算で 50% 以上 Ready なら、未Readyプレイヤー全員へ催促する。
			for pid,player in pairs(g_players) do
				if player.alive and not player.ready and player.team then
					announce(player.name..' are you ready? -> "?mm ready(?mm r)"',pid)
					g_ready_reminder_players[pid]=true
				end
			end
		else
			clearReadyReminderIfIneligible()
		end
	end

	processAutoBattle()

	g_tick_count=g_tick_count+1
	if g_tick_count>=60 then
		g_tick_count=0
		-- RED/BLUE 表示中は試合前・pause中も強制heartbeatを送り、WebMapの状態消失を復元する。
		if g_in_game or g_webmap_battle_area_visible then
			sendWebMapBattleArea(true)
		elseif hasAircraftCarrier() then
			-- Manual carriers also need reconnect/receiver-reload synchronization.
			sendWebMapBattleArea(true)
		end
		for team,positions in pairs(team_vehicle_positions) do
			local text='['..team..']\n'
			for i,pos in ipairs(positions) do
				text=text..string.format(' #%d vid=%d\n  raw  x=%.0f h=%.0f y=%.0f\n',i,pos.vehicle_id,pos.x,pos.h,pos.y)
				if pos.dx then
					text=text..string.format('  dec  x=%.0f h=%.0f y=%.0f\n  f1=%g f2=%g\n',pos.dx,pos.dh,pos.dy,pos.f1,pos.f2)
				else
					text=text..'  decode failed\n'
				end
				local dname=g_decoded_names[pos.vehicle_id]
				if dname then
					text=text..'  name='..dname..'\n'
				end
			end
			--server.announce('[VehiclePos]',text,-1)
		end
		-- 次サイクルのTXキュー構築
		refreshIffNameTokens()
	end
end

function onPlayerJoin(steam_id, name, peer_id, is_admin, is_auth)
	ciwsInvalidateFriendlies()
	g_ui_reset_requested=true
	local steam_id_64=tostring(steam_id)
	g_player_steam_ids[peer_id]=steam_id_64
	resumeLoggedOutPlayer(peer_id, steam_id_64, name)

	if not is_auth and g_savedata.auto_auth then
		server.addAuth(peer_id)
	end
    object_id, is_success = server.getPlayerCharacterID(peer_id)
	local is_active = false
	server.setCharacterItem(object_id, 2, 15, is_active, 100, 100)
	server.setCharacterItem(object_id, 3, 6, is_active, 0, 0)
	server.setCharacterItem(object_id, 4, 8, is_active, 0, 0)
	server.setCharacterItem(object_id, 5, 17, is_active, 100, 100)
	server.setCharacterItem(object_id, 6, 11, is_active, 100, 100)
	if g_savedata.auto_admin and (steam_id_64 == '76561198925749199' or steam_id_64 =='76561198024666675' or steam_id_64 == '76561197994178477') then
		server.addAdmin(peer_id)
		announce("ANATAHA ADMIN DEATH", peer_id)
	end
end

function onPlayerLeave(steam_id, name, peer_id, admin, auth)
	ciwsInvalidateFriendlies()
	peer_id=peer_id//1|0
	local steam_id_64=tostring(steam_id or g_player_steam_ids[peer_id] or '')
	clearCenterInfoPopups(peer_id)
	clearBoundaryWarningPopups(peer_id)
	g_popup_hide_peers[peer_id]=nil
	g_overlay_popup_hide_until[peer_id]=nil
	if not (g_in_game and logoutPlayer(peer_id, steam_id_64)) then
		leave(peer_id)
	end
	g_player_steam_ids[peer_id]=nil
	despawnSupply(peer_id)
end

function onPlayerDie(steam_id, name, peer_id, is_admin, is_auth)
	peer_id=peer_id//1|0
	kill(peer_id)
end

function onButtonPress(vehicle_id, peer_id, button_name)
	vehicle_id=vehicle_id//1|0
	peer_id=peer_id//1|0
	if not peer_id or peer_id<0 then return end
	local character_id, is_success=server.getPlayerCharacterID(peer_id)
	if not is_success then return end

	if button_name=='?mm die' then
		kill(peer_id)
		return
	elseif button_name=='?mm ready' then
		ready(peer_id)
		return
	end

	if isSupply(vehicle_id) then
		if not server.getVehicleButton(vehicle_id, button_name).on then return end
		local item_supply=g_item_supply_buttons[button_name]
		if item_supply then
			local slot,equipment_id,v1,v2=table.unpack(item_supply)
			slot=findEmptySlot(character_id, slot)
			if not slot then
				announce('Inventory is full.', peer_id)
				return
			end
			server.setCharacterItem(character_id, slot, equipment_id, false, v1, v2)
		elseif button_name=='Join RED' then
			join(peer_id, 'RED')
		elseif button_name=='Join BLUE' then
			join(peer_id, 'BLUE')
		elseif button_name=='Join PINK' then
			join(peer_id, 'PINK')
		elseif button_name=='Join YLW' then
			join(peer_id, 'YLW')
		elseif button_name=='Leave' then
			leave(peer_id)
		elseif button_name=='Clear Large Equipment' then
			server.setCharacterItem(character_id, 1, 0, false)
		elseif button_name=='Clear Small Equipments' then
			for i=2,9 do
				server.setCharacterItem(character_id, i, 0, false)
			end
		elseif button_name=='Clear Outfit' then
			server.setCharacterItem(character_id, 10, 0, false)
		end
		return
	end

	if not g_savedata.ammo_supply then return end

	local equipment_data=g_ammo_supply_buttons[button_name]
	if not equipment_data then return end
	local equipment_id,amount,ammo_type=table.unpack(equipment_data)

	local current_equipment_id=server.getCharacterItem(character_id, 1)
	if current_equipment_id>0 then
		if current_equipment_id~=equipment_id then
			announce('Your large inventory is full.', peer_id)
		end
		return
	end

	local vehicle=findVehicle(vehicle_id)
	if vehicle and vehicle.ammo[ammo_type]==0 then
		announce('Out of ammo.', peer_id)
		return
	end

	server.setCharacterItem(character_id, 1, equipment_id, true, amount)

	if vehicle then
		local remain_ammo=vehicle.ammo[ammo_type]-1
		if remain_ammo>=0 then
			vehicle.ammo[ammo_type]=remain_ammo
			announce('Ammo here! (Remain:'..tostring(remain_ammo)..')', peer_id)
			return
		end
	end
	announce('Ammo here!', peer_id)
end

function linkSpawnedVehicle(peer_id, vehicle_id)
	local player=g_players[peer_id]
	if not player or not player.alive then return false end

	local vehicle=registerVehicle(vehicle_id, player)
	if not vehicle or not vehicle.alive then return false end

	player.vehicle_id=vehicle_id
	player.awaiting_vehicle=false
	g_vehicle_owners[vehicle_id]=peer_id
	if g_has_webmap then
		bindVehicleTeamToWebMap(vehicle_id, player.team)
		-- 自分でスポーンして紐付いた車両も、復元用にWebMapへ登録する。
		requestWebMapVehicleCache(peer_id, vehicle)
	end
	g_player_status_dirty=true
	return true
end

-- チーム参加前にスポーンした車両を、他のプレイヤーの使用を妨げずに登録する。
function linkOwnedVehicleOnJoin(peer_id)
	if not g_savedata.auto_link_on_spawn then return 'missing' end
	local steam_id=getPlayerSteamId(peer_id)
	local record=steam_id and g_spawned_vehicle_by_steam[steam_id] or nil
	if not record or g_pending_vehicle_despawns[record.vehicle_id] then return 'missing' end
	local existing=findVehicle(record.vehicle_id)
	if existing and not existing.alive then return 'missing' end
	local data,ok=server.getVehicleData(record.vehicle_id)
	if not ok or not data then return 'unavailable' end
	if isDeadGroupVehicle(record.vehicle_id,data.group_id) then return 'unavailable' end
	if isVehicleGroupUsedByOtherPlayer(data.group_id, record.vehicle_id, peer_id) then return 'unavailable' end
	if linkSpawnedVehicle(peer_id, record.vehicle_id) then return 'linked' end
	return 'unavailable'
end

-- 同じ車両のプレイヤーを優先し、子車両はグループ ID で照合する。
local function findOtherTeamVehiclePlayer(peer_id, team, vehicle_id, group_id)
	local group_player
	for player_key,other in pairs(g_players) do
		if player_key~=peer_id and other.alive and other.team~=team and other.vehicle_id>=0 then
			if other.vehicle_id==vehicle_id then return other end
			local linked_vehicle=findVehicle(other.vehicle_id)
			if linked_vehicle and group_id~=nil and linked_vehicle.group_id==group_id then
				group_player=other
			end
		end
	end
	return group_player
end

function onPlayerSit_(peer_id, vehicle_id, seat_name)
	if not peer_id or not vehicle_id then return end
	vehicle_id=vehicle_id//1|0
	peer_id=peer_id//1|0
	local player=g_players[peer_id]
	if not player or not player.alive then return end

	-- 子車両への着席でも、グループに紐付いている相手チームの車両を上書きしない。
	local seated_vehicle=findVehicle(vehicle_id)
	if not seated_vehicle then
		local data,ok=server.getVehicleData(vehicle_id)
		if not ok or not data then return end
		seated_vehicle=data
	end
	if isDeadGroupVehicle(vehicle_id,seated_vehicle.group_id) then return end
	if findOtherTeamVehiclePlayer(peer_id, player.team, vehicle_id, seated_vehicle.group_id) then return end

	-- 着席時は Matchmaker 側の所有車両を更新する。ただし WebMap キャッシュは登録しない。
	local vehicle=registerVehicle(vehicle_id, player)
	if vehicle and vehicle.alive then
		player.vehicle_id=vehicle_id
		player.awaiting_vehicle=false
		if g_has_webmap then
			bindVehicleTeamToWebMap(vehicle_id, player.team)
		end
	end
	g_player_status_dirty=true
	return vehicle and vehicle.alive
end

function onCharacterSit(object_id, vehicle_id, seat_name)
	local peer_id=findPeerIdByCharacterId(object_id)
	-- NPC など、プレイヤーに紐付かない character の着席イベントは無視する。
	if not peer_id then return end
	onPlayerSit_(peer_id, vehicle_id, seat_name)
end

function findPeerIdByCharacterId(object_id)
	for _,player_info in ipairs(server.getPlayers()) do
		if object_id==server.getPlayerCharacterID(player_info.id) then
			return player_info.id
		end
	end
end


function getParentID(group_id, vehicle_id)
	return g_group_parents[deadGroupKey(group_id)] or g_group_parents[group_id] or vehicle_id
end

function enqueueVehicleLinkRequest(peer_id, vehicle_id)
	g_pending_link_requests[vehicle_id]=peer_id
end

function processPendingVehicleDespawns()
	-- 処理中に新しい Despawn イベントが発生しても、次の tick で処理する。
	local pending_vehicle_despawns=g_pending_vehicle_despawns
	g_pending_vehicle_despawns={}
	if not next(pending_vehicle_despawns) then return end

	for vehicle_id in pairs(pending_vehicle_despawns) do
		local group_id=g_pending_vehicle_despawn_groups[vehicle_id]
		if group_id then
			noteDeadGroupVehicleDespawn(vehicle_id,group_id)
			local members=g_group_members[deadGroupKey(group_id)]
			if members then members[tostring(vehicle_id)]=nil end
		end
		unregisterVehicle(vehicle_id)
		for i=#g_iff_vehicles,1,-1 do
			if g_iff_vehicles[i]==vehicle_id then
				table.remove(g_iff_vehicles,i)
			end
		end
		if g_savedata.iff_vehicles then
			for i=#g_savedata.iff_vehicles,1,-1 do
				if g_savedata.iff_vehicles[i]==vehicle_id then
					table.remove(g_savedata.iff_vehicles,i)
				end
			end
		end
		if g_savedata.iff_dynamic_vehicles then
			for i=#g_savedata.iff_dynamic_vehicles,1,-1 do
				if g_savedata.iff_dynamic_vehicles[i].vehicle_id==vehicle_id then
					table.remove(g_savedata.iff_dynamic_vehicles,i)
					-- 想定外に消えた旗用 IFF は次の tick で置き直す。
					g_iff_layout_dirty=true
				end
			end
		end
		g_vehicle_owners[vehicle_id]=nil
		g_pending_vehicle_despawn_groups[vehicle_id]=nil
		forgetSpawnedVehicle(vehicle_id)
		g_pending_link_requests[vehicle_id]=nil
		g_webmap_restore_link_requests[vehicle_id]=nil
		clearDebugVehicle(vehicle_id)
		if group_id then clearGroupParentIfEmpty(group_id) end
	end
	g_iff_keypad_cache={}  -- IFF台数変化時はキャッシュをクリア
end

function onVehicleDespawn(vehicle_id, peer_id)
	vehicle_id=vehicle_id//1|0
	g_weapon_link_checked[vehicle_id]=nil
	local vehicle=findVehicle(vehicle_id)
	local contact=g_ciws_contacts[vehicle_id]
	local group_id=(vehicle and vehicle.group_id) or (contact and contact.group_id)
	if not group_id and type(server.getVehicleData)=='function' then
		local ok,data,is_success=true,server.getVehicleData(vehicle_id)
		if ok and is_success and data then group_id=data.group_id end
	end
	local group_key=deadGroupKey(group_id)
	local parent_id=group_key and (g_group_parents[group_key] or g_group_parents[group_id])
	if not parent_id then parent_id=vehicle_id end
	g_pending_vehicle_despawn_groups[vehicle_id]=group_id
	if g_in_game and vehicle_id==parent_id and not g_explicit_despawn_vehicles[tostring(vehicle_id)]
		and not g_explicit_despawn_groups[group_key] then
		beginDeadGroup(vehicle_id,vehicle and vehicle.player and vehicle.player.team,'parent_despawn',group_id,parent_id,vehicle and vehicle.player)
	end
	if group_id then noteDeadGroupVehicleDespawn(vehicle_id,group_id) end
	ciwsForgetSpawned(vehicle_id)
	ciwsForgetContact(vehicle_id)
	forgetAircraftCarrierVehicle(vehicle_id)
	g_pending_vehicle_despawns[vehicle_id]=true
end

function onVehicleSpawn(vehicle_id, peer_id, x, y, z, cost, group_id)
	vehicle_id=vehicle_id//1|0
	if reconcileDeadGroupReuse(group_id,vehicle_id) then
		g_pending_link_requests[vehicle_id]=nil
		g_vehicle_owners[vehicle_id]=nil
		return
	end
	forgetVehicleFromOtherDeadGroups(vehicle_id,group_id)
	ciwsRememberContact(vehicle_id,group_id)
	peer_id=peer_id//1|0
	local parent_id=getParentID(group_id, vehicle_id)
	if not g_group_parents[deadGroupKey(group_id)] and not g_group_parents[group_id] then
		persistGroupParent(group_id,parent_id)
	end
	rememberGroupVehicle(group_id,vehicle_id)
	if vehicle_id==parent_id then rememberGroupParentPosition(group_id,parent_id) end
	if vehicle_id==parent_id and g_savedata.auto_link_on_spawn and g_players[peer_id] then
		enqueueVehicleLinkRequest(peer_id, vehicle_id)
	end
	g_vehicle_owners[vehicle_id] = peer_id
	-- 観戦者の ?mm order 用に、プレイヤーが自分でスポーンした親ビークルを SteamID で記録する。
	-- アドオン等のスポーン（peer_id<0）は対象外。WebMap への登録はコンポーネント取得後の onVehicleLoad で行う。
	if vehicle_id==parent_id and peer_id>=0 then
		local steam_id=getPlayerSteamId(peer_id)
		if steam_id then
			setSpawnedVehicleOwner(steam_id, vehicle_id, nil)
			g_spectator_cache_requests[vehicle_id]=peer_id
		end
	end
	-- SGAC でチームに入っているプレイヤーが親ビークルをスポーンしたら、WebMap に WeaponLink の確認を頼む。
	-- WebMap はリンク一覧が 0 件のときだけ全員に警告する。
	if vehicle_id==parent_id and peer_id>=0 then
		requestWebMapWeaponLinkCheck(peer_id, vehicle_id)
	end
	-- cache restore 成功イベントで保留した親ビークルなら、スポーン完了を契機に所有者を再紐付けする。
	tryLinkRestoredVehicle(vehicle_id)
end

function onVehicleLoad(vehicle_id)
	local ciws_data,ciws_ok=server.getVehicleData(vehicle_id)
	if ciws_ok and ciws_data and isDeadGroupVehicle(vehicle_id,ciws_data.group_id) then
		g_pending_link_requests[vehicle_id]=nil
		g_webmap_restore_link_requests[vehicle_id]=nil
		g_spectator_cache_requests[vehicle_id]=nil
		return
	end
	if ciws_ok and ciws_data then
		forgetVehicleFromOtherDeadGroups(vehicle_id,ciws_data.group_id)
		ciwsRememberContact(vehicle_id,ciws_data.group_id)
		rememberGroupVehicle(ciws_data.group_id,vehicle_id)
		local parent_id=getParentID(ciws_data.group_id,vehicle_id)
		if vehicle_id==parent_id then rememberGroupParentPosition(ciws_data.group_id,parent_id) end
	end
	if isAircraftCarrierVehicle(vehicle_id) then
		alignAircraftCarrierVehicle(vehicle_id)
		return
	end
	-- debug1 が BLUE に割り当てた車両は、復元・スポーン元プレイヤーへの
	-- 自動リンクで直後に上書きされないようにする。
	if g_debug_vehicle_ids[vehicle_id] then
		local result=debugJoinVehicle(vehicle_id)
		if result=='assigned' or result=='pending' then
			g_pending_link_requests[vehicle_id]=nil
			return
		end
	end

	if tryLinkRestoredVehicle(vehicle_id) then
		g_pending_link_requests[vehicle_id]=nil
		return
	end

	-- registerVehicleでコンポーネントを取得したいのでロードしてから登録
	local peer_id=g_pending_link_requests[vehicle_id]
	g_pending_link_requests[vehicle_id]=nil
	local spectator_peer_id=g_spectator_cache_requests[vehicle_id]
	g_spectator_cache_requests[vehicle_id]=nil

	if peer_id and linkSpawnedVehicle(peer_id, vehicle_id) then return end
	if spectator_peer_id and g_players[spectator_peer_id] and g_players[spectator_peer_id].vehicle_id<0 then
		if linkOwnedVehicleOnJoin(spectator_peer_id)=='linked' then return end
	end
	-- チーム未参加でスポーンした車両は、試合管理に登録せず WebMap キャッシュだけ登録する。
	if spectator_peer_id then cacheSpectatorSpawnedVehicle(spectator_peer_id, vehicle_id) end
end

function onVehicleDamaged(vehicle_id, damage_amount, voxel_x, voxel_y, voxel_z, body_index)
	vehicle_id=vehicle_id//1|0
	if damage_amount<=0 then return end

	damage_amount=damage_amount//1|0
	if addAircraftCarrierDamage(vehicle_id, damage_amount, voxel_x, voxel_y, voxel_z) then return end

	local vehicle=findVehicle(vehicle_id)
	if not vehicle then return end

	vehicle.damage_in_frame=vehicle.damage_in_frame+damage_amount
	g_player_status_dirty=true
end

-- チャットに "mm o" / "Mm o" / "/mm o" と打たれたときも "?mm o" と同じに扱う。
-- 先頭が "?" のものはゲームが onCustomCommand に渡すので対象にしない(二重実行を避ける)。
-- 2語目が既存のコマンド名・別名のときだけ実行し、"mm 了解" のような普通の会話は無視する。
function onChatMessage(sender_peer_id, sender_name, message)
	if type(message)~='string' then return end
	local text=message:gsub('^%s+',''):gsub('%s+$','')
	if text:sub(1,1)=='/' then text=text:sub(2):gsub('^%s+','') end
	local tokens={}
	for token in text:gmatch('%S+') do tokens[#tokens+1]=token end
	if #tokens<2 or tokens[1]:lower()~='mm' then return end
	local sub_command=tokens[2]
	if sub_command~='iff' and not findCommand(sub_command) then
		local lower=sub_command:lower()
		if not findCommand(lower) then return end
		sub_command=lower
	end
	local peer_id=sender_peer_id//1|0
	local is_admin,is_auth=false,false
	for _,player_info in pairs(server.getPlayers()) do
		if player_info.id==peer_id then
			is_admin=player_info.admin==true
			is_auth=player_info.auth==true
			break
		end
	end
	onCustomCommand('?mm '..table.concat(tokens,' ',2), peer_id, is_admin, is_auth, '?mm', sub_command, table.unpack(tokens,3))
end

function onCustomCommand(full_message, peer_id, is_admin, is_auth, command, sub_command, ...)
	peer_id=peer_id//1|0
	if command=='?event' then
		if sub_command=='webmap_popup_hide' then
			handleOverlayPopupHide(peer_id, ...)
			return
		end
		handleWebMapCacheEvent(sub_command, ...)
		return
	end
	if command~='?mm' then return end

	if not sub_command or sub_command=='' then
		showHelp(peer_id, is_admin, is_auth)
		showSettings(peer_id)
		return
	end

	local args={...}
	for i=#args,1,-1 do
		if args[i]=='' then args[i]=nil end
	end

	-- iff 複合コマンドの解決（"iff create all" など）
	local effective_sub=sub_command
	local arg_offset=0
	if sub_command=='iff' then
		local p1=args[1] or ''
		local p2=args[2] or ''
		if p1~='' and p2~='' and findCommand('iff '..p1..' '..p2) then
			effective_sub='iff '..p1..' '..p2
			arg_offset=2
		elseif p1~='' and findCommand('iff '..p1) then
			effective_sub='iff '..p1
			arg_offset=1
		end
	end

	local command_define=findCommand(effective_sub)
	if not command_define then
		announce('Command "'..effective_sub..'" not found.', peer_id)
		return
	end
	if not checkAuth(command_define, is_admin, is_auth) then
		announce('Permission denied.', peer_id)
		return
	end

	if command_define.changes_flag_setup and not canChangeFlagSetup(peer_id) then return end

	local cmd_args={}
	for i=arg_offset+1,#args do cmd_args[#cmd_args+1]=args[i] end
	if command_define.args and not validateArgs(command_define, cmd_args, peer_id) then
		return
	end
	command_define.action(peer_id, is_admin, is_auth, table.unpack(cmd_args))
end

-- Player Functions --

function join(peer_id, team, force)
	--if g_in_game and not force then return end
	local name, is_success=server.getPlayerName(peer_id)
	if not is_success then return end
	local vehicle_id = -1
	local previous_player=g_players[peer_id]
	if previous_player and previous_player.vehicle_id > 0 then
		local previous_vehicle=findVehicle(previous_player.vehicle_id)
		local other=findOtherTeamVehiclePlayer(peer_id, team, previous_player.vehicle_id, previous_vehicle and previous_vehicle.group_id)
		if not other then
			vehicle_id=previous_player.vehicle_id
		elseif previous_vehicle and previous_vehicle.player==previous_player then
			-- チーム変更前の紐付けを引き継げない時は、同じ車両に残るプレイヤーに戻す。
			previous_vehicle.player=other.vehicle_id==previous_vehicle.vehicle_id and other or nil
			if previous_vehicle.alive then
				setVehicleMaxHp(previous_vehicle, getVehicleMaxHp(previous_vehicle))
			end
		end
	end

	local player={
		id=peer_id,
		name=name,
		trimmed_name=trim(name),
		team=team,
		alive=true,
		-- 車両登録に必要な操作は許可しつつ、参戦するまでは勝敗判定から外す。
		awaiting_vehicle=g_in_game and (vehicle_id<0 or not previous_player or not previous_player.alive or previous_player.awaiting_vehicle),
		ready=g_in_game,
		vehicle_id=vehicle_id,
		popup_name='player_status_'..(peer_id//1|0),
	}
	g_players[peer_id]=player

	-- Matchmaker 側の車両紐付けは復元するが、onPlayerSit_ は WebMap キャッシュを登録しない。
	local character_id=server.getPlayerCharacterID(peer_id)
	local sit_vehicle_id,is_seated=server.getCharacterVehicle(character_id)
	local has_seat=is_seated and sit_vehicle_id and sit_vehicle_id>=0
	if not (has_seat and onPlayerSit_(peer_id, sit_vehicle_id, '')) then
		-- 着席で紐付けが変わらない場合は、引き継いだ自車を新しいチームで更新する。
		local vehicle=findVehicle(player.vehicle_id)
		if vehicle and vehicle.alive then
			if not vehicle.player or vehicle.player==previous_player then
				vehicle.player=player
			end
			player.awaiting_vehicle=false
			if g_has_webmap then bindVehicleTeamToWebMap(player.vehicle_id, team) end
		elseif not has_seat and player.vehicle_id<0 then
			linkOwnedVehicleOnJoin(peer_id)
		end
	end

	g_team_status_dirty=true

	ciwsInvalidateFriendlies()
	g_player_status_dirty=true

	announce('You joined to '..team..'.', peer_id)

	stopCountdown()
	clearReadyReminderIfIneligible()
end

-- ログアウト中のプレイヤーは peer_id ではなく SteamID64 をキーにして保持する。
-- peer_id は再接続時に変わるため、古い peer_id を使い続けない。
function getLoggedOutPlayerKey(steam_id)
	return 'logout:'..tostring(steam_id)
end

function logoutPlayer(peer_id, steam_id)
	local player=g_players[peer_id]
	if not player or not g_in_game or not steam_id or steam_id=='' then return false end

	clearReadyReminderPopup(peer_id)
	player.steam_id=tostring(steam_id)
	player.logged_out=true

	g_players[peer_id]=nil
	g_players[getLoggedOutPlayerKey(player.steam_id)]=player
	g_team_status_dirty=true
	ciwsInvalidateFriendlies()
	g_player_status_dirty=true
	g_finish_dirty=true

	-- ログアウト中も player.alive と vehicle_id は保持して、車両ダメージを反映する。
	-- ただし勝敗判定では Logout を生存者に数えず、Logout だけのチームは敗北扱いにする。
	announce(player.name..' logged out.', -1)
	return true
end

function resumeLoggedOutPlayer(peer_id, steam_id, name)
	local player_key=getLoggedOutPlayerKey(steam_id)
	local player=g_players[player_key]
	if not player or not player.logged_out then return false end

	g_players[player_key]=nil
	player.id=peer_id
	player.name=name
	player.trimmed_name=trim(name)
	player.steam_id=tostring(steam_id)
	player.logged_out=false
	g_players[peer_id]=player

	local vehicle=findVehicle(player.vehicle_id)
	if vehicle then
		vehicle.player=player
		g_vehicle_owners[player.vehicle_id]=peer_id
		if g_has_webmap then
			bindVehicleTeamToWebMap(player.vehicle_id, player.team)
		end
	end

	-- WebMap 復元待ちの車両も、新しい peer_id で紐付け直す。
	for _,request in pairs(g_webmap_restore_link_requests) do
		if request.steam_id==player.steam_id then
			request.peer_id=peer_id
		end
	end

	g_team_status_dirty=true

	ciwsInvalidateFriendlies()
	g_player_status_dirty=true
	announce(player.name..' rejoined the battle.', -1)
	return true
end

function removeLoggedOutPlayers()
	local removed=false
	for player_key,player in pairs(g_players) do
		if player.logged_out then
			unregisterPopup(player.popup_name)
			g_players[player_key]=nil
			removed=true
		end
	end
	if removed then
		g_team_status_dirty=true
		ciwsInvalidateFriendlies()
		g_player_status_dirty=true
	end
end

function leave(peer_id)
	local player=g_players[peer_id]
	if not player then return end
	clearReadyReminderPopup(peer_id)
	unregisterPopup(player.popup_name)
	g_players[peer_id]=nil
	g_team_status_dirty=true
	ciwsInvalidateFriendlies()
	g_player_status_dirty=true
	clearReadyReminderIfIneligible()

	announce('You leaved from '..player.team..'.', peer_id)

	if g_in_game then
		g_finish_dirty=true
	else
		if player.ready then
			stopCountdown()
		else
			startCountdown()
		end
	end
	local cmd = '?iff_force_leave '..peer_id
	server.command(cmd)
end

-- シャッフル結果を全員に知らせる。before は {[peer_id]=シャッフル前のチーム名}（なければ新規参加扱い）。
function announceShuffleResult(before)
	local entries={}
	local name_width,team_width=0,0
	local team_members={}
	local team_order={}
	for _,team in ipairs(g_default_teams) do team_order[#team_order+1]=team end
	for peer_id,player in pairs(g_players) do
		local name=tostring(player.name)
		entries[#entries+1]={id=peer_id,name=name,team=player.team,prev=before[peer_id]}
		name_width=math.min(99,math.max(name_width,#name))
		team_width=math.min(99,math.max(team_width,#tostring(player.team),#tostring(before[peer_id] or '')))
		if not team_members[player.team] then
			team_members[player.team]={}
			local known=false
			for _,team in ipairs(team_order) do if team==player.team then known=true end end
			if not known then team_order[#team_order+1]=player.team end
		end
	end
	table.sort(entries,function(a,b)
		if a.name~=b.name then return a.name<b.name end
		return a.id<b.id
	end)
	-- 「元 -> 先」ごとに名前をまとめる。シャッフル前にチームがなかった人は "New" として扱う。
	local groups,group_order={},{}
	local function group_key(prev,team) return (prev or 'New')..' -> '..team end
	local function add_group(prev,team)
		local key=group_key(prev,team)
		if not groups[key] then groups[key]={}; group_order[#group_order+1]=key end
		return groups[key]
	end
	for _,from in ipairs(team_order) do
		for _,to in ipairs(team_order) do
			if from~=to then add_group(from,to) end
		end
	end
	for _,to in ipairs(team_order) do add_group(nil,to) end
	local moved_count=0
	for _,e in ipairs(entries) do
		table.insert(team_members[e.team],e.name)
		if e.prev~=e.team then
			table.insert(add_group(e.prev,e.team),e.name)
			moved_count=moved_count+1
		end
	end
	announce('===== Teams Shuffled =====',-1)
	if moved_count==0 then
		announce('No one moved.',-1)
	end
	for _,key in ipairs(group_order) do
		local names=groups[key]
		if #names>0 then
			announce(key..' ('..#names..')',-1)
			announce('  '..table.concat(names,', '),-1)
		end
	end
	announce('===== New Teams =====',-1)
	for _,team in ipairs(team_order) do
		local members=team_members[team]
		if members then
			announce(string.format('%-'..team_width..'s (%d): %s',team,#members,table.concat(members,', ')),-1)
		end
	end
end

function shuffle(team_count, exec_peer_id)
	local peer_ids={}
	local before={}
	for peer_id,player in pairs(g_players) do
		player.ready=false
		before[peer_id]=player.team
		table.insert(peer_ids, peer_id)
	end

	if #peer_ids<1 then
		announce('Player not enough.', exec_peer_id)
		return
	end

	for i=1,#peer_ids do
		local pick=math.random(1, #peer_ids)
		local peer_id=peer_ids[pick]
		local team=g_default_teams[1+(i-1)%team_count]
		g_players[peer_id].team=team
		-- WebMapAddon
		if g_has_webmap then
			local vehicle=findVehicle(g_players[peer_id].vehicle_id)
			if vehicle and vehicle.alive then
				bindVehicleTeamToWebMap(g_players[peer_id].vehicle_id, team)
			end
		end
		table.remove(peer_ids, pick)
	end

	stopCountdown()
	clearReadyReminderIfIneligible()
	g_team_status_dirty=true
	ciwsInvalidateFriendlies()
	g_player_status_dirty=true
	announceShuffleResult(before)
end

function shuffle2(team_count, exec_peer_id)
	-- Constrained shuffle with history and multi-team support
	local peer_list = {}
	local before = {}
	for peer_id, player in pairs(g_players) do
		player.ready = false
		before[peer_id] = player.team
		table.insert(peer_list, peer_id)
	end
	if #peer_list < 1 then
		announce('Player not enough.', exec_peer_id)
		return
	end
	table.sort(peer_list, function(a,b) return tostring(a) < tostring(b) end)

	team_count = tonumber(team_count) or 2
	if team_count < 2 then team_count = 2 end

	local n = #peer_list
	-- build team names (use g_default_teams when available)
	local teamNames = {}
	for i=1,team_count do teamNames[i] = g_default_teams[i] or ('TEAM'..tostring(i)) end
	-- SteamID64 is the persistent identity used by Shuffle2 history.
	local playerKeys = {}
	for _, peer_id in ipairs(peer_list) do
		playerKeys[peer_id] = get_shuffle_history_player_key(peer_id)
	end

	-- compute team sizes fairly
	local base = math.floor(n / team_count)
	local r = n % team_count
	local teamSizes = {}
	for i=1,team_count do teamSizes[i] = base end

	-- Distribute remainder players to randomly selected teams so RED is not always larger.
	local teamOrder = {}
	for i=1,team_count do teamOrder[i] = i end
	for i=team_count,2,-1 do
		local j = math.random(i)
		teamOrder[i], teamOrder[j] = teamOrder[j], teamOrder[i]
	end
	for i=1,r do teamSizes[teamOrder[i]] = teamSizes[teamOrder[i]] + 1 end

	-- Apply the handicap only in SGAC when teams cannot be even.
	local fixedTeams = {}
	if g_savedata.game_mode_sjac == false and r > 0 and base > 0 then
		local anchorPeerId = nil
		for _, peer_id in ipairs(peer_list) do
			if matches_shuffle_profile(playerKeys[peer_id]) then
				anchorPeerId = peer_id
				break
			end
		end
		if anchorPeerId then
			local smallerTeams = {}
			for i=1,team_count do
				if teamSizes[i] == base then table.insert(smallerTeams, i) end
			end
			if #smallerTeams > 0 then
				fixedTeams[anchorPeerId] = smallerTeams[math.random(1, #smallerTeams)]
			end
		end
	end

	-- Previous team map (SteamID64 -> teamName)
	local prev_map = {}
	if g_savedata.shuffle_history and #g_savedata.shuffle_history > 0 then
		local latest = g_savedata.shuffle_history[1]
		if latest then
			for player_key, t in pairs(latest) do prev_map[tostring(player_key)] = t end
		end
	end

	local pairCounts = build_pair_counts()

	local chosen = heuristic_assign(peer_list, prev_map, pairCounts, teamSizes, teamNames, 12, playerKeys, fixedTeams)
	if not chosen then
		announce('shuffle2: heuristic fallback failed, falling back to simple shuffle.', exec_peer_id)
		shuffle(team_count, exec_peer_id)
		return
	end

	-- apply assignment
	for t=1,#chosen.teams do
		local teamName = teamNames[t]
		for _, pid in ipairs(chosen.teams[t]) do
			g_players[pid].team = teamName
			if g_has_webmap then
				local vehicle = findVehicle(g_players[pid].vehicle_id)
				if vehicle and vehicle.alive then
					bindVehicleTeamToWebMap(g_players[pid].vehicle_id, teamName)
				end
			end
		end
	end

	stopCountdown()
	clearReadyReminderIfIneligible()
	g_team_status_dirty = true
	ciwsInvalidateFriendlies()
	g_player_status_dirty = true

	-- save history ()
	g_savedata.shuffle_history = g_savedata.shuffle_history or {}
	local roundMap = {}
	for _, pid in ipairs(peer_list) do roundMap[playerKeys[pid]] = g_players[pid].team end
	table.insert(g_savedata.shuffle_history, 1, roundMap)
	while #g_savedata.shuffle_history > SHUFFLE_HISTORY_K do table.remove(g_savedata.shuffle_history) end

	--全体にシャッフル完了を通知
	announceShuffleResult(before)

end

function dismiss(team, peer_id)
	if g_in_game or g_in_countdown then return end

	local remove_peer_ids={}
	for peer_id,p in pairs(g_players) do
		if p.team==team then
			unregisterPopup(p.popup_name)
			table.insert(remove_peer_ids, peer_id)
		end
	end

	if #remove_peer_ids>0 then
		for i=1,#remove_peer_ids do
			clearReadyReminderPopup(remove_peer_ids[i])
			g_players[remove_peer_ids[i]]=nil
		end
		g_team_status_dirty=true
		ciwsInvalidateFriendlies()
		g_player_status_dirty=true
		clearReadyReminderIfIneligible()
		announce('Team '..team..' dismissed.', peer_id)
	else
		announce('Team '..team..' not found.', peer_id)
	end
end

function kill(peer_id, known_vehicle_id)
	if not g_in_game then return end
	local player=g_players[peer_id]
	if not player or not player.alive then return end
	local vehicle_id=player.vehicle_id
	-- 車両の撃破で呼ぶ側は、先に player.vehicle_id を -1 にするため、撃破された車両の ID を known_vehicle_id で渡す（WebMap のキルログとの照合に使う）。
	local killed_vehicle_id=known_vehicle_id or vehicle_id
	player.alive=false
	player.vehicle_id=-1
	if not player.awaiting_vehicle and isVipPlayer(player) then
		g_vip.defeated_teams[player.team]=true
		notify('VIP Defeated', player.name..' was defeated. Team '..player.team..' loses.', 9, -1)
	end
	g_player_status_dirty=true

	if vehicle_id>=0 then
		for _,p in pairs(g_players) do
			if p.alive and p.vehicle_id==vehicle_id then
				vehicle_id=-1
				break
			end
		end
		if vehicle_id>=0 then
			local vehicle=findVehicle(vehicle_id)
			beginDeadGroup(vehicle_id,player.team,'player_death',vehicle and vehicle.group_id,nil,vehicle and vehicle.player or player)
			if vehicle then vehicle.alive=false end
		end
	end

	requestKillLog(player.name, killed_vehicle_id)
	g_finish_dirty=true
end

function ready(peer_id)
	if g_in_game then return end
	local player=g_players[peer_id]
	if not player then return end
	clearReadyReminderPopup(peer_id)
	if not player.alive then
		player.alive=true
		g_player_status_dirty=true
	end
	if not player.ready then
		player.ready=true
		-- 全チーム合算の準備完了人数をカウント
		local ready_count=0
		local total_count=0
		for _,p in pairs(g_players) do
			if p.alive and p.team then
				total_count=total_count+1
				if p.ready then
					ready_count=ready_count+1
				end
			end
		end
		announce(player.name..' is ready! ('..ready_count..'/'..total_count..')', -1)
		startCountdown()
		g_player_status_dirty=true
	end
end

function readyAll(peer_id)
	if g_in_game then return end
	for peer_id,player in pairs(g_players) do
		if player.alive and not player.ready then
			player.ready=true
		end
	end
	clearReadyReminderPopup(-1)
	startCountdown(true, peer_id)
	g_player_status_dirty=true
end

function wait(peer_id)
	if g_in_game then return end
	local player=g_players[peer_id]
	if not player then return end
	if not player.alive then
		player.alive=true
		g_player_status_dirty=true
	end
	if player.ready then
		player.ready=false
		g_player_status_dirty=true
		stopCountdown()
		clearReadyReminderIfIneligible()
	end
end

-- Vehicle Functions --

function findVehicle(vehicle_id)
	for i=1,#g_vehicles do
		local vehicle=g_vehicles[i]
		if vehicle.vehicle_id==vehicle_id then
			return vehicle,i
		end
	end
end

function deadGroupKey(group_id)
	if group_id==nil then return nil end
	-- 12 と 12.0 を同じ鍵にする(コールバックが浮動小数で渡す場合がある)
	local n=tonumber(group_id)
	if n and n==n and math.abs(n)~=math.huge then
		return tostring(n//1==n and (n//1|0) or n)
	end
	return tostring(group_id)
end

local function vehicleIdKey(vehicle_id)
	return vehicle_id~=nil and tostring(vehicle_id) or nil
end

local function normalizeVehicleId(vehicle_id)
	local id=tonumber(vehicle_id)
	if not id or id~=id or math.abs(id)==math.huge then return nil end
	return id//1|0
end

local function ensureDeadGroupRecordMaps(record)
	if not record then return end
	if type(record.vehicle_ids)~='table' then record.vehicle_ids={} end
	if type(record.near_vehicle_ids)~='table' then record.near_vehicle_ids={} end
	if type(record.far_vehicle_ids)~='table' then record.far_vehicle_ids={} end
	if type(record.unresolved_vehicle_ids)~='table' then record.unresolved_vehicle_ids={} end
	if type(record.classified_vehicle_ids)~='table' then record.classified_vehicle_ids={} end
	if type(record.requested_vehicle_ids)~='table' then record.requested_vehicle_ids={} end
	if type(record.cleanup_notice_ticks)~='table' then record.cleanup_notice_ticks={} end
	return record
end

local function addUniqueVehicleId(ids,seen,vehicle_id)
	local id=normalizeVehicleId(vehicle_id)
	if id and not seen[tostring(id)] then
		seen[tostring(id)]=true
		ids[#ids+1]=id
	end
end

local function safeGetVehicleGroup(group_id)
	if not group_id or type(server.getVehicleGroup)~='function' then return {},false end
	local ok,ids,is_success=true,server.getVehicleGroup(group_id)
	if not ok or type(ids)~='table' or is_success==false then return {},false end
	return ids,true
end

local function isVehicleConfirmedInGroup(vehicle_id,group_id)
	if type(server.getVehicleData)~='function' then return nil end
	local id=normalizeVehicleId(vehicle_id)
	if not id then return nil end
	local ok,data,is_success=true,server.getVehicleData(id)
	if not ok then return nil end
	if is_success==false then return false end
	if is_success~=true or type(data)~='table' or data.group_id==nil then return nil end
	return deadGroupKey(data.group_id)==deadGroupKey(group_id)
end

local function safeGetVehiclePosition(vehicle_id)
	if type(server.getVehiclePos)~='function' then return nil,false end
	local ok,transform,is_success=true,server.getVehiclePos(vehicle_id)
	if not ok or is_success~=true or not transform then return nil,false end
	local pos_ok,x,y,z=true,matrix.position(transform)
	if not pos_ok or type(x)~='number' or type(y)~='number' or type(z)~='number' then return nil,false end
	return {x=x,y=y,z=z},true
end

function rememberGroupVehicle(group_id,vehicle_id)
	local group_key=deadGroupKey(group_id)
	local id=normalizeVehicleId(vehicle_id)
	if not group_key or not id then return end
	local members=g_group_members[group_key]
	if not members then members={};g_group_members[group_key]=members end
	members[tostring(id)]=true
	local record=g_dead_groups[group_key]
	if record then
		record.vehicle_ids=record.vehicle_ids or {}
		if not record.vehicle_ids[tostring(id)] then
			record.vehicle_ids[tostring(id)]=true
			ciwsInvalidateFriendlies()
		end
	end
end

function getGroupVehicleIdsForCleanup(group_id,extra_ids)
	local ids,seen={},{}
	local native_ids,native_ok=safeGetVehicleGroup(group_id)
	if native_ok then
		for _,id in ipairs(native_ids) do addUniqueVehicleId(ids,seen,id) end
	end
	local group_key=deadGroupKey(group_id)
	if not native_ok then
		local function addConfirmed(id)
			if isVehicleConfirmedInGroup(id,group_id)==true then addUniqueVehicleId(ids,seen,id) end
		end
		for id in pairs(g_group_members[group_key] or {}) do addConfirmed(id) end
		for id,contact in pairs(g_ciws_contacts or {}) do
			if deadGroupKey(contact.group_id)==group_key then addConfirmed(id) end
		end
		for _,vehicle in ipairs(g_vehicles or {}) do
			if deadGroupKey(vehicle.group_id)==group_key then addConfirmed(vehicle.vehicle_id) end
		end
		local record=g_dead_groups[group_key]
		for id in pairs(record and record.vehicle_ids or {}) do addConfirmed(id) end
	end
	for _,id in ipairs(extra_ids or {}) do
		local id_key=vehicleIdKey(normalizeVehicleId(id))
		if native_ok and id_key and seen[id_key] then
			-- The current group listing is authoritative for this ID.
		elseif isVehicleConfirmedInGroup(id,group_id)==true then
			addUniqueVehicleId(ids,seen,id)
		end
	end
	table.sort(ids)
	return ids,native_ok
end

function notifyWebMapPlannedDespawn(vehicle_ids)
	if not g_has_webmap then return end
	local ids,seen={},{}
	for _,id in ipairs(vehicle_ids or {}) do addUniqueVehicleId(ids,seen,id) end
	table.sort(ids)
	for first=1,#ids,20 do
		local command_ids={}
		for i=first,math.min(first+19,#ids) do command_ids[#command_ids+1]=tostring(ids[i]) end
		server.command('?wm cleanup_despawn '..table.concat(command_ids,' '))
	end
end

local function markExplicitDespawn(group_id,vehicle_ids,whole_group)
	local group_key=deadGroupKey(group_id)
	local operation={
		group_id=group_id,whole_group=whole_group==true,remaining={},
		delete_ticks={},issued={},confirmation_failures={},pending=false,
	}
	for _,id in ipairs(vehicle_ids or {}) do
		local key=vehicleIdKey(id)
		if key then
			operation.remaining[key]=true
			g_explicit_despawn_vehicles[key]=operation
		end
	end
	if group_key and operation.whole_group then
		g_explicit_despawn_groups[group_key]=operation
	end
	return operation
end

local function clearExplicitDespawnVehicle(vehicle_id)
	local key=vehicleIdKey(vehicle_id)
	local operation=key and g_explicit_despawn_vehicles[key]
	if not operation then return end
	g_explicit_despawn_vehicles[key]=nil
	operation.remaining[key]=nil
	if not next(operation.remaining) then
		local group_key=deadGroupKey(operation.group_id)
		if group_key and g_explicit_despawn_groups[group_key]==operation then
			g_explicit_despawn_groups[group_key]=nil
		end
	end
end

local function removePendingExplicitDespawn(operation)
	operation.pending=false
	for i=#g_pending_explicit_despawns,1,-1 do
		if g_pending_explicit_despawns[i]==operation then table.remove(g_pending_explicit_despawns,i) end
	end
	if not next(operation.remaining or {}) then
		local group_key=deadGroupKey(operation.group_id)
		if group_key and g_explicit_despawn_groups[group_key]==operation then
			g_explicit_despawn_groups[group_key]=nil
		end
	end
end

local function clearExplicitDespawnOperation(operation)
	for id in pairs(operation.remaining or {}) do
		if g_explicit_despawn_vehicles[id]==operation then clearExplicitDespawnVehicle(id) end
	end
	local group_key=deadGroupKey(operation.group_id)
	if group_key and g_explicit_despawn_groups[group_key]==operation then
		g_explicit_despawn_groups[group_key]=nil
	end
	removePendingExplicitDespawn(operation)
end

local function queueExplicitDespawn(operation,vehicle_ids,retry_group_enumeration)
	local missing,seen={},{ }
	for _,id in ipairs(vehicle_ids or {}) do
		local normalized=normalizeVehicleId(id)
		local key=normalized and tostring(normalized)
		if key then
			if not operation.remaining[key] then
				operation.remaining[key]=true
				g_explicit_despawn_vehicles[key]=operation
			end
			if not operation.delete_ticks[key] and not seen[key] then
				seen[key]=true
				missing[#missing+1]=normalized
			end
		end
	end
	if #missing>0 then
		if g_has_webmap then notifyWebMapPlannedDespawn(missing) end
		local delay=g_has_webmap and g_cleanup_notice_ticks or 0
		local delete_tick=(g_game_tick_serial or 0)+delay
		for _,id in ipairs(missing) do operation.delete_ticks[tostring(id)]=delete_tick end
	end
	if retry_group_enumeration and operation.whole_group then operation.awaiting_group_enumeration=true end
	if not operation.pending and (next(operation.remaining) or operation.awaiting_group_enumeration) then
		operation.pending=true
		g_pending_explicit_despawns[#g_pending_explicit_despawns+1]=operation
	end
	return #missing
end

local function getExplicitDespawnTargetStatus(vehicle_id,group_id)
	if type(server.getVehicleData)~='function' then return nil end
	local ok,data,is_success=true,server.getVehicleData(vehicle_id)
	if not ok then return nil end
	if is_success==false then return false end
	if is_success~=true or type(data)~='table' then return nil end
	if group_id==nil then return true end
	if data.group_id==nil then return nil end
	return deadGroupKey(data.group_id)==deadGroupKey(group_id)
end

local function currentExplicitDespawnIds(operation)
	local extras={}
	for id in pairs(operation.remaining or {}) do extras[#extras+1]=tonumber(id) or id end
	if operation.whole_group then
		local ids,native_ok=getGroupVehicleIdsForCleanup(operation.group_id,extras)
		if native_ok then
			local seen={}
			for _,id in ipairs(ids) do seen[tostring(id)]=true end
			for _,id in ipairs(extras) do
				local key=tostring(id)
				if not seen[key] then
					local status=getExplicitDespawnTargetStatus(id,operation.group_id)
					if status==false then
						clearExplicitDespawnVehicle(id)
					else
						ids[#ids+1]=id
						seen[key]=true
					end
				end
			end
			table.sort(ids)
		end
		return ids,native_ok
	end
	table.sort(extras)
	return extras,true
end

local function rescheduleExplicitDespawn(operation,vehicle_ids)
	local retry_ids,seen={},{ }
	for _,id in ipairs(vehicle_ids or {}) do addUniqueVehicleId(retry_ids,seen,id) end
	if #retry_ids==0 then
		removePendingExplicitDespawn(operation)
		return
	end
	if g_has_webmap then notifyWebMapPlannedDespawn(retry_ids) end
	local delay=g_has_webmap and g_cleanup_notice_ticks or 0
	local delete_tick=(g_game_tick_serial or 0)+delay
	for _,id in ipairs(retry_ids) do
		local key=tostring(id)
		operation.delete_ticks[key]=delete_tick
		operation.issued[key]=nil
	end
end

function processPendingExplicitDespawns()
	local current_tick=g_game_tick_serial or 0
	local pending=g_pending_explicit_despawns
	for i=#pending,1,-1 do
		local operation=pending[i]
		if not operation.pending then
			table.remove(pending,i)
		else
			local current_ids,native_ok
			if operation.enumeration_terminal then
				current_ids={}
				for id in pairs(operation.remaining or {}) do
					current_ids[#current_ids+1]=tonumber(id) or id
				end
				native_ok=false
			else
				current_ids,native_ok=currentExplicitDespawnIds(operation)
			end
			local enumeration_abandoned=false
			if operation.whole_group then
				if native_ok then
					operation.awaiting_group_enumeration=false
					operation.enumeration_failures=0
				elseif not operation.enumeration_terminal then
					operation.awaiting_group_enumeration=true
					operation.enumeration_failures=(operation.enumeration_failures or 0)+1
					if operation.enumeration_failures>=(g_explicit_despawn_retry_limit or 60) then
						operation.enumeration_terminal=true
						operation.awaiting_group_enumeration=false
						if #current_ids>0 then
							operation.use_individual_fallback=true
						else
							clearExplicitDespawnOperation(operation)
							enumeration_abandoned=true
						end
					end
				else
					operation.awaiting_group_enumeration=false
				end
				if not enumeration_abandoned then
					queueExplicitDespawn(operation,current_ids,operation.awaiting_group_enumeration)
				end
			end
			if not enumeration_abandoned then
				local due_ids,unknown_ids={},{ }
				operation.confirmation_failures=operation.confirmation_failures or {}
				for _,id in ipairs(current_ids) do
					local key=tostring(id)
					if operation.remaining[key] and g_explicit_despawn_vehicles[key]==operation and not operation.issued[key] then
						local status=getExplicitDespawnTargetStatus(id,operation.group_id)
						if status==true then
							operation.confirmation_failures[key]=nil
							if current_tick>=(operation.delete_ticks[key] or math.huge) then due_ids[#due_ids+1]=id end
						elseif status==false then
							operation.confirmation_failures[key]=nil
							clearExplicitDespawnVehicle(id)
							operation.delete_ticks[key]=nil
						else
							local failures=(operation.confirmation_failures[key] or 0)+1
						operation.confirmation_failures[key]=failures
							if failures>=(g_explicit_despawn_retry_limit or 60) then
								operation.use_individual_fallback=true
								clearExplicitDespawnVehicle(id)
								operation.delete_ticks[key]=nil
							else
								unknown_ids[#unknown_ids+1]=id
							end
						end
					end
				end

				local not_ready=false
				if operation.whole_group then
					for _,id in ipairs(current_ids) do
						local key=tostring(id)
						if operation.remaining[key] and g_explicit_despawn_vehicles[key]==operation
							and not operation.issued[key] and current_tick<(operation.delete_ticks[key] or math.huge) then
							not_ready=true
							break
						end
					end
				end

				local failed_ids={}
				if operation.whole_group and native_ok and not operation.use_individual_fallback and not not_ready and #unknown_ids==0 and #current_ids>0 then
					local all_members_confirmed=true
					for _,id in ipairs(current_ids) do
						if not operation.issued[tostring(id)] and getExplicitDespawnTargetStatus(id,operation.group_id)~=true then
							all_members_confirmed=false
							break
						end
					end
					if all_members_confirmed then
						local ok,result=true,server.despawnVehicleGroup(operation.group_id,true)
						if ok and result~=false then
							operation.issued_group=true
							removePendingExplicitDespawn(operation)
						else
							operation.use_individual_fallback=true
						end
					end
				end

				if operation.pending and (not operation.whole_group or operation.use_individual_fallback) then
					for _,id in ipairs(due_ids) do
						local key=tostring(id)
						local ok,result=true,server.despawnVehicle(id,true)
						if ok and result~=false then
							operation.issued[key]=true
						else
							failed_ids[#failed_ids+1]=id
						end
					end
				end
				for _,id in ipairs(unknown_ids) do failed_ids[#failed_ids+1]=id end

				if operation.pending then
					local remaining_to_issue=false
					for id in pairs(operation.remaining) do
						local key=tostring(id)
						if g_explicit_despawn_vehicles[key]==operation and not operation.issued[key] then
							remaining_to_issue=true
						end
					end
					if not remaining_to_issue and not operation.awaiting_group_enumeration then
						removePendingExplicitDespawn(operation)
					elseif #failed_ids>0 then
						rescheduleExplicitDespawn(operation,failed_ids)
					end
				end
			end
		end
	end
end

function cancelPendingExplicitDespawnsForFinish(vehicle_ids)
	local covered={}
	for _,id in ipairs(vehicle_ids or {}) do covered[tostring(normalizeVehicleId(id))]=true end
	local pending=g_pending_explicit_despawns
	for i=#pending,1,-1 do
		local operation=pending[i]
		local all_covered=true
		for id in pairs(operation.remaining or {}) do
			if not covered[id] then all_covered=false;break end
		end
		if all_covered then clearExplicitDespawnOperation(operation) end
	end
end

function plannedDespawnVehicle(vehicle_id)
	local id=normalizeVehicleId(vehicle_id)
	if not id then return false end
	local group_id
	local vehicle=findVehicle(id)
	local contact=g_ciws_contacts and g_ciws_contacts[id]
	if vehicle then group_id=vehicle.group_id elseif contact then group_id=contact.group_id end
	if not group_id and type(server.getVehicleData)=='function' then
		local ok,data,is_success=true,server.getVehicleData(id)
		if ok and is_success and data then group_id=data.group_id end
	end
	local existing=g_explicit_despawn_vehicles[tostring(id)]
	if existing then
		if existing.group_id==nil or group_id==nil or deadGroupKey(existing.group_id)==deadGroupKey(group_id) then return true end
		clearExplicitDespawnVehicle(id)
	end
	local ids={id}
	if g_has_webmap then
		local operation=markExplicitDespawn(group_id,ids,false)
		queueExplicitDespawn(operation,ids)
		return true
	end
	markExplicitDespawn(group_id,ids,false)
	notifyWebMapPlannedDespawn(ids)
	local ok,result=true,server.despawnVehicle(id,true)
	if not ok then clearExplicitDespawnVehicle(id);return false end
	if result==false then clearExplicitDespawnVehicle(id) end
	return result
end

function plannedDespawnVehicleGroup(group_id,extra_ids)
	local ids,native_ok=getGroupVehicleIdsForCleanup(group_id,extra_ids)
	local group_key=deadGroupKey(group_id)
	if not group_key then return false,ids end
	local existing=group_key and g_explicit_despawn_groups[group_key]
	if existing then
		if existing.pending then
			local retry_group=not native_ok and not existing.enumeration_terminal
			if not existing.enumeration_terminal then existing.awaiting_group_enumeration=not native_ok end
			queueExplicitDespawn(existing,ids,retry_group)
		end
		return true,ids
	end
	if g_has_webmap then
		if native_ok and #ids==0 then return true,ids end
		local operation=markExplicitDespawn(group_id,ids,true)
		operation.awaiting_group_enumeration=not native_ok
		queueExplicitDespawn(operation,ids,not native_ok)
		return operation.pending==true,ids
	end
	local operation=markExplicitDespawn(group_id,ids,true)
	notifyWebMapPlannedDespawn(ids)
	local ok,result=true,server.despawnVehicleGroup(group_id,true)
	if not ok or result==false then
		for _,id in ipairs(ids) do
			if not operation.remaining[tostring(id)] then
				operation.remaining[tostring(id)]=true
				g_explicit_despawn_vehicles[tostring(id)]=operation
			end
			notifyWebMapPlannedDespawn({id})
			local vehicle_ok,vehicle_result=true,server.despawnVehicle(id,true)
			if not vehicle_ok or vehicle_result==false then clearExplicitDespawnVehicle(id) end
		end
	end
	if not next(operation.remaining) then clearExplicitDespawnOperation(operation) end
	return ok and result~=false,ids
end

function persistGroupParent(group_id,parent_id)
	local group_key=deadGroupKey(group_id)
	if not group_key or not parent_id then return end
	g_group_parents[group_key]=parent_id
	if g_savedata then
		g_savedata.group_parents=g_savedata.group_parents or {}
		g_savedata.group_parents[group_key]=parent_id
	end
end

function rememberGroupParentPosition(group_id,parent_id,transform)
	local group_key=deadGroupKey(group_id)
	if not group_key or not parent_id then return nil end
	local current_tick=g_game_tick_serial or 0
	local cache=g_group_parent_positions[group_key]
	if cache and cache.tick==current_tick then return cache,true end
	if not transform then
		local pos,ok=safeGetVehiclePosition(parent_id)
		if not ok then return cache,false end
		cache=pos
	else
		local ok,x,y,z=true,matrix.position(transform)
		if not ok or type(x)~='number' or type(y)~='number' or type(z)~='number' then return cache,false end
		cache={x=x,y=y,z=z}
	end
	cache.tick=current_tick
	local sampled_at_ms=type(server.getTimeMillisec)=='function' and server.getTimeMillisec() or nil
	if type(sampled_at_ms)~='number' then sampled_at_ms=current_tick*1000/60 end
	cache.sampled_at_ms=sampled_at_ms
	g_group_parent_positions[group_key]=cache
	if g_savedata then
		g_savedata.group_parent_positions=g_savedata.group_parent_positions or {}
		g_savedata.group_parent_positions[group_key]={x=cache.x,y=cache.y,z=cache.z,sampled_at_ms=cache.sampled_at_ms}
	end
	return cache,true
end

local function getRememberedGroupParentPosition(group_id)
	local group_key=deadGroupKey(group_id)
	return g_group_parent_positions[group_key] or (g_savedata and g_savedata.group_parent_positions and g_savedata.group_parent_positions[group_key])
end

local function collectDeadGroupMembers(record)
	ensureDeadGroupRecordMaps(record)
	local ids,seen={},{}
	local native_ids,native_ok=safeGetVehicleGroup(record.group_id)
	if native_ok then
		for _,id in ipairs(native_ids) do addUniqueVehicleId(ids,seen,id) end
		local current={}
		for _,id in ipairs(ids) do current[tostring(id)]=true end
		local changed=false
		for id in pairs(record.vehicle_ids or {}) do
			if not current[tostring(id)] then
				changed=true
				clearExplicitDespawnVehicle(id)
				record.near_vehicle_ids[tostring(id)]=nil
				record.far_vehicle_ids[tostring(id)]=nil
				record.unresolved_vehicle_ids[tostring(id)]=nil
				record.classified_vehicle_ids[tostring(id)]=nil
				record.requested_vehicle_ids[tostring(id)]=nil
			end
		end
		if not changed then for id in pairs(current) do if not record.vehicle_ids[id] then changed=true;break end end end
		record.vehicle_ids=current
		g_group_members[deadGroupKey(record.group_id)]=current
		if changed then ciwsInvalidateFriendlies() end
		return ids,native_ok
	end
	local candidates,candidate_seen={},{}
	local function addCandidate(id)
		local vehicle_id=normalizeVehicleId(id)
		if vehicle_id and not candidate_seen[tostring(vehicle_id)] then
			candidate_seen[tostring(vehicle_id)]=true
			candidates[#candidates+1]=vehicle_id
		end
	end
	for id in pairs(g_group_members[deadGroupKey(record.group_id)] or {}) do addCandidate(id) end
	for id,contact in pairs(g_ciws_contacts or {}) do
		if deadGroupKey(contact.group_id)==deadGroupKey(record.group_id) then addCandidate(id) end
	end
	for _,vehicle in ipairs(g_vehicles or {}) do
		if deadGroupKey(vehicle.group_id)==deadGroupKey(record.group_id) then addCandidate(vehicle.vehicle_id) end
	end
	for id in pairs(record.vehicle_ids or {}) do addCandidate(id) end
	addCandidate(record.parent_id)
	local group_key=deadGroupKey(record.group_id)
	for _,id in ipairs(candidates) do
		local key=tostring(id)
		local belongs=isVehicleConfirmedInGroup(id,record.group_id)
		if belongs==true then
			addUniqueVehicleId(ids,seen,id)
			record.vehicle_ids[key]=true
			record.unresolved_vehicle_ids[key]=nil
			rememberGroupVehicle(record.group_id,id)
		elseif belongs==nil then
			record.vehicle_ids[key]=true
			record.unresolved_vehicle_ids[key]=true
		else
			record.vehicle_ids[key]=nil
			record.near_vehicle_ids[key]=nil
			record.far_vehicle_ids[key]=nil
			record.unresolved_vehicle_ids[key]=nil
					record.classified_vehicle_ids[key]=nil
			record.requested_vehicle_ids[key]=nil
			local members=g_group_members[group_key]
			if members then members[key]=nil end
			ciwsInvalidateFriendlies()
		end
	end
	return ids,native_ok
end

local function groupTeamForDeath(group_id,vehicle_id,player)
	if player and player.team then return player.team end
	local vehicle=findVehicle(vehicle_id)
	if vehicle and vehicle.player and vehicle.player.team then return vehicle.player.team end
	for _,candidate in ipairs(g_vehicles or {}) do
		if candidate.group_id==group_id and candidate.player and candidate.player.team then
			return candidate.player.team
		end
	end
	for _,candidate in pairs(g_players or {}) do
		if candidate.vehicle_id==vehicle_id and candidate.team then return candidate.team end
	end
	return nil
end

local function classifyDeadGroupVehicle(record,vehicle_id,parent_position,finalize)
	ensureDeadGroupRecordMaps(record)
	local key=tostring(vehicle_id)
	if record.classified_vehicle_ids[key] then
		record.unresolved_vehicle_ids[key]=nil
		return record.near_vehicle_ids[key] and true or false
	end
	if not finalize and record.near_vehicle_ids[key] then
		record.unresolved_vehicle_ids[key]=nil
		return true
	end
	if not finalize and record.far_vehicle_ids[key] then
		record.unresolved_vehicle_ids[key]=nil
		return false
	end
	local function setClassification(near)
		if near then
			record.near_vehicle_ids[key]=true
			record.far_vehicle_ids[key]=nil
		else
			record.near_vehicle_ids[key]=nil
			record.far_vehicle_ids[key]=true
		end
		record.unresolved_vehicle_ids[key]=nil
		if finalize then record.classified_vehicle_ids[key]=true end
		return near
	end
	if vehicle_id==record.parent_id or findVehicle(vehicle_id) then
		return setClassification(true)
	end
	local data,components_ok
	if type(server.getVehicleComponents)=='function' then
		local ok,result,available=true,server.getVehicleComponents(vehicle_id)
		if ok then data,components_ok=result,available end
	end
	local seats=components_ok and data and data.components and data.components.seats
	local seats_known=type(seats)=='table'
	local has_seat=seats_known and next(seats)~=nil
	local position,position_ok=safeGetVehiclePosition(vehicle_id)
	local parent=parent_position or record.parent_position
	if not parent then parent=getRememberedGroupParentPosition(record.group_id) end
	if has_seat then
		return setClassification(true)
	end
	if position_ok and parent and seats_known then
		local dx,dy,dz=position.x-parent.x,position.y-parent.y,position.z-parent.z
		return setClassification(dx*dx+dy*dy+dz*dz<=50*50)
	end
	if finalize then
		record.near_vehicle_ids[key]=nil
		record.far_vehicle_ids[key]=nil
	end
	record.unresolved_vehicle_ids[key]=true
	return nil
end

local function rebaseSavedTimestamp(timestamp_ms,saved_now_ms,current_now_ms)
	if type(timestamp_ms)~='number' then return timestamp_ms end
	local elapsed=math.max(saved_now_ms-timestamp_ms,0)
	return current_now_ms-elapsed
end

local function rebaseDeadGroupTimes(record,saved_now_ms,current_now_ms)
	if type(record.dead_at_ms)=='number' and type(record.deadline_ms)=='number' then
		local duration=math.max(record.deadline_ms-record.dead_at_ms,0)
		local remaining=clamp(record.deadline_ms-saved_now_ms,0,duration)
		record.dead_at_ms=rebaseSavedTimestamp(record.dead_at_ms,saved_now_ms,current_now_ms)
		record.deadline_ms=current_now_ms+remaining
	else
		if type(record.dead_at_ms)=='number' then
			record.dead_at_ms=rebaseSavedTimestamp(record.dead_at_ms,saved_now_ms,current_now_ms)
		end
		if type(record.deadline_ms)=='number' then
			local keep_sec=clamp(tonumber(record.keep_sec) or 60,0,1200)
			local remaining=clamp(record.deadline_ms-saved_now_ms,0,math.max(keep_sec,1)*1000)
			record.deadline_ms=current_now_ms+remaining
		end
	end
	for _,field in ipairs({'parent_position_at_ms','near_due_ms'}) do
		if type(record[field])=='number' then
			record[field]=rebaseSavedTimestamp(record[field],saved_now_ms,current_now_ms)
		end
	end
	if type(record.parent_position)=='table' and type(record.parent_position.sampled_at_ms)=='number' then
		record.parent_position.sampled_at_ms=rebaseSavedTimestamp(record.parent_position.sampled_at_ms,saved_now_ms,current_now_ms)
	end
	for _,request in pairs(record.requested_vehicle_ids or {}) do
		if type(request)=='table' and type(request.at_ms)=='number' then
			request.at_ms=rebaseSavedTimestamp(request.at_ms,saved_now_ms,current_now_ms)
		end
	end
	if type(record.group_delete_requested)=='table' and type(record.group_delete_requested.at_ms)=='number' then
		record.group_delete_requested.at_ms=rebaseSavedTimestamp(record.group_delete_requested.at_ms,saved_now_ms,current_now_ms)
	end
end

function restoreDeadGroupRuntimeIndex()
	g_dead_groups=g_dead_groups or {}
	local current_now_ms
	if type(server.getTimeMillisec)=='function' then
		local ok,result=true,server.getTimeMillisec()
		if ok and type(result)=='number' and result==result and math.abs(result)~=math.huge then current_now_ms=result end
	end
	local saved_now_ms=tonumber(g_savedata and g_savedata.dead_group_clock_ms)
	if current_now_ms and saved_now_ms then
		for _,record in pairs(g_dead_groups) do rebaseDeadGroupTimes(record,saved_now_ms,current_now_ms) end
		for _,position in pairs(g_savedata.group_parent_positions or {}) do
			if type(position)=='table' and type(position.sampled_at_ms)=='number' then
				position.sampled_at_ms=rebaseSavedTimestamp(position.sampled_at_ms,saved_now_ms,current_now_ms)
			end
		end
	end
	if g_savedata then g_savedata.dead_group_clock_ms=current_now_ms end
	for group_key,record in pairs(g_dead_groups) do
		record.group_id=record.group_id or tonumber(group_key) or group_key
		ensureDeadGroupRecordMaps(record)
		-- The game tick counter restarts on script reload. Resend outstanding
		-- notices before using a fresh five-tick window.
		record.cleanup_notice_ticks={}
		record.group_missing_ticks=nil -- 失敗の連続 tick 数は、読み込み直しでは引き継がずに数え直す
		local remaining=tonumber(record.near_remaining_ticks)
		if not remaining then
			local old_start=tonumber(record.start_tick) or 0
			local old_due=tonumber(record.near_due_tick) or old_start+60
			remaining=math.max(old_due-old_start,0)
		end
		record.near_remaining_ticks=clamp(remaining//1|0,0,60)
		record.start_tick=g_game_tick_serial or 0
		record.near_due_tick=(g_game_tick_serial or 0)+record.near_remaining_ticks
		if record.parent_id then persistGroupParent(record.group_id,record.parent_id) end
		for id in pairs(record.vehicle_ids) do rememberGroupVehicle(record.group_id,id) end
	end
	ciwsInvalidateFriendlies()
end

function applyMissileKeepSetting(value)
	local keep_sec=tonumber(value)
	if not keep_sec or keep_sec~=keep_sec or math.abs(keep_sec)==math.huge then keep_sec=60 end
	keep_sec=clamp(keep_sec//1|0,0,1200)
	g_savedata.missile_keep_sec=keep_sec
	for _,record in pairs(g_dead_groups or {}) do
		ensureDeadGroupRecordMaps(record)
		local previous=tonumber(record.keep_sec)
		if previous==nil and type(record.deadline_ms)=='number' and type(record.dead_at_ms)=='number' then
			previous=math.max(0,math.floor((record.deadline_ms-record.dead_at_ms)/1000))
		end
		if previous==nil then previous=60 end
		if keep_sec>previous and type(record.dead_at_ms)=='number' then
			record.keep_sec=keep_sec
			record.deadline_ms=record.dead_at_ms+math.max(keep_sec,1)*1000
		elseif record.keep_sec==nil then
			record.keep_sec=previous
		end
	end
	return keep_sec
end

function beginDeadGroup(vehicle_id,team,reason,group_id,parent_id,player)
	if not g_in_game or not vehicle_id then return nil end
	local id=normalizeVehicleId(vehicle_id)
	if not id or g_explicit_despawn_vehicles[tostring(id)] then return nil end
	local vehicle=findVehicle(id)
	local contact=g_ciws_contacts and g_ciws_contacts[id]
	group_id=group_id or (vehicle and vehicle.group_id) or (contact and contact.group_id)
	if not group_id and type(server.getVehicleData)=='function' then
		local ok,data,is_success=true,server.getVehicleData(id)
		if ok and is_success and data then group_id=data.group_id end
	end
	if group_id==nil then return nil end
	local group_key=deadGroupKey(group_id)
	if g_explicit_despawn_groups[group_key] then return nil end
	parent_id=parent_id or g_group_parents[group_key] or g_group_parents[group_id] or id
	if not g_group_parents[group_key] and not g_group_parents[group_id] then persistGroupParent(group_id,parent_id) end
	local record=g_dead_groups[group_key]
	if not record then
		local dead_at_ms=type(server.getTimeMillisec)=='function' and server.getTimeMillisec() or nil
		if type(dead_at_ms)~='number' then dead_at_ms=(g_game_tick_serial or 0)*1000/60 end
		local keep_sec=clamp(tonumber(g_savedata.missile_keep_sec) or 60,0,1200)//1|0
		record={
			group_id=group_id,
			parent_id=parent_id,
			team=team or groupTeamForDeath(group_id,id,player),
			reason=reason,
			keep_sec=keep_sec,
			dead_at_ms=dead_at_ms,
			deadline_ms=dead_at_ms+math.max(keep_sec,1)*1000,
			start_tick=g_game_tick_serial or 0,
			near_due_tick=(g_game_tick_serial or 0)+60,
			near_remaining_ticks=60,
			vehicle_ids={},
			near_vehicle_ids={},
			far_vehicle_ids={},
			unresolved_vehicle_ids={},
			classified_vehicle_ids={},
			requested_vehicle_ids={},
		}
		g_dead_groups[group_key]=record
		if g_savedata then g_savedata.dead_groups=g_dead_groups end
		persistGroupParent(group_id,parent_id)
		local parent_position=rememberGroupParentPosition(group_id,parent_id)
		if parent_position then
			record.parent_position={x=parent_position.x,y=parent_position.y,z=parent_position.z}
			record.parent_position_at_ms=parent_position.sampled_at_ms or dead_at_ms
		end
		ciwsInvalidateFriendlies()
	end
	record.vehicle_ids=record.vehicle_ids or {}
	record.near_vehicle_ids=record.near_vehicle_ids or {}
	record.far_vehicle_ids=record.far_vehicle_ids or {}
	record.unresolved_vehicle_ids=record.unresolved_vehicle_ids or {}
	record.classified_vehicle_ids=record.classified_vehicle_ids or {}
	record.requested_vehicle_ids=record.requested_vehicle_ids or {}
	record.parent_id=record.parent_id or parent_id
	if not record.team then record.team=team or groupTeamForDeath(group_id,id,player) end
	collectDeadGroupMembers(record)
	if not record.parent_position then
		local cached=getRememberedGroupParentPosition(group_id)
		if cached then
			record.parent_position={x=cached.x,y=cached.y,z=cached.z}
			record.parent_position_at_ms=record.parent_position_at_ms or cached.sampled_at_ms or record.dead_at_ms
		end
	end
	for _,member_id in ipairs((function() local out={};for member_key in pairs(record.vehicle_ids) do out[#out+1]=tonumber(member_key) or member_key end;return out end)()) do
		classifyDeadGroupVehicle(record,member_id,record.parent_position,false)
	end
	return record
end

local function deadGroupHasLiveLink(record)
	for _,vehicle in ipairs(g_vehicles or {}) do
		local player=vehicle.player
		local registered=player and isRegisteredPlayer(player)
		local debug_registered=player and player.is_debug_vehicle_player and g_debug_vehicle_players[vehicle.vehicle_id]==player
		if deadGroupKey(vehicle.group_id)==deadGroupKey(record.group_id) and vehicle.alive and player and player.alive
			and player.vehicle_id==vehicle.vehicle_id and (registered or debug_registered) then
			return true
		end
	end
	return false
end

local function removeDeadGroupRecord(group_key,record)
	if g_dead_groups[group_key]~=record then return end
	g_dead_groups[group_key]=nil
	if g_savedata and g_savedata.dead_groups then g_savedata.dead_groups[group_key]=nil end
	ciwsInvalidateFriendlies()
	sendWebMapMissileKeepSec()
end

local function refreshDeadGroupPresence(record)
	ensureDeadGroupRecordMaps(record)
	local native_ids,native_ok=safeGetVehicleGroup(record.group_id)
	if not native_ok then return false end
	local present,seen={},{}
	for _,id in ipairs(native_ids) do addUniqueVehicleId(present,seen,id) end
	if #present==0 then
		if next(record.vehicle_ids or {}) then ciwsInvalidateFriendlies() end
		record.vehicle_ids={}
		g_group_members[deadGroupKey(record.group_id)]={}
		return true
	end
	local old=record.vehicle_ids or {}
	local current={}
	for _,id in ipairs(present) do current[tostring(id)]=true end
	local changed=false
	for id in pairs(old) do
		if not current[tostring(id)] then
			changed=true
			clearExplicitDespawnVehicle(id)
			record.near_vehicle_ids[tostring(id)]=nil
			record.far_vehicle_ids[tostring(id)]=nil
			record.unresolved_vehicle_ids[tostring(id)]=nil
			record.classified_vehicle_ids[tostring(id)]=nil
			record.requested_vehicle_ids[tostring(id)]=nil
		end
	end
	if not changed then for id in pairs(current) do if not old[id] then changed=true;break end end end
	record.vehicle_ids=current
	g_group_members[deadGroupKey(record.group_id)]=current
	for _,id in ipairs(present) do rememberGroupVehicle(record.group_id,id) end
	if changed then ciwsInvalidateFriendlies() end
	return true
end

local function dropDeadGroupVehicle(record,vehicle_id)
	local key=tostring(vehicle_id)
	ensureDeadGroupRecordMaps(record)
	local group_key=deadGroupKey(record.group_id)
	local members=g_group_members[group_key]
	if members then members[key]=nil end
	local contact=g_ciws_contacts and g_ciws_contacts[vehicle_id]
	if contact and deadGroupKey(contact.group_id)==group_key then ciwsForgetContact(vehicle_id) end
	noteDeadGroupVehicleDespawn(vehicle_id,record.group_id)
end

local function deadGroupVehicleIsPresentInGroup(vehicle_id,group_id)
	local ids,native_ok=safeGetVehicleGroup(group_id)
	if native_ok then
		local key=tostring(normalizeVehicleId(vehicle_id))
		for _,id in ipairs(ids) do
			if tostring(normalizeVehicleId(id))==key then return true end
		end
		return false
	end
	return isVehicleConfirmedInGroup(vehicle_id,group_id)
end

local function queueDeadGroupCleanupNotices(record,vehicle_ids,now_ms,already_notified)
	ensureDeadGroupRecordMaps(record)
	local current_tick=g_game_tick_serial or 0
	local due,seen={},{}
	for _,id in ipairs(vehicle_ids or {}) do
		local normalized=normalizeVehicleId(id)
		if normalized then
			local key=tostring(normalized)
			local request=record.requested_vehicle_ids[key]
			local retry_wait=request and now_ms-(request.at_ms or 0)<1000
			local notice=record.cleanup_notice_ticks[key]
			local notice_expired=type(notice)=='table'
				and current_tick-(notice.notified_tick or -math.huge)>=g_cleanup_notice_ttl_ticks-g_cleanup_notice_ticks
			if already_notified or (not retry_wait and (type(notice)~='table' or notice_expired)) then
				addUniqueVehicleId(due,seen,normalized)
			end
		end
	end
	if #due==0 then return end
	local notice_delay=g_has_webmap and g_cleanup_notice_ticks or 0
	for _,id in ipairs(due) do
		record.cleanup_notice_ticks[tostring(id)]={
			notified_tick=current_tick,
			delete_tick=current_tick+notice_delay,
		}
	end
	if g_has_webmap and not already_notified then notifyWebMapPlannedDespawn(due) end
end

local function requestDeadGroupVehicleDeletes(record,vehicle_ids,now_ms,_,allow_delete)
	ensureDeadGroupRecordMaps(record)
	local candidates,seen={},{ }
	for _,id in ipairs(vehicle_ids or {}) do
		local normalized=normalizeVehicleId(id)
		local key=normalized and tostring(normalized)
		local request=key and record.requested_vehicle_ids[key]
		if normalized and (not request or now_ms-(request.at_ms or 0)>=1000) then
			addUniqueVehicleId(candidates,seen,normalized)
		end
	end
	queueDeadGroupCleanupNotices(record,candidates,now_ms)
	if not allow_delete then return end
	local current_tick=g_game_tick_serial or 0
	for _,id in ipairs(candidates) do
		local key=tostring(id)
		local notice=record.cleanup_notice_ticks[key]
		if type(notice)=='table' and current_tick>=(notice.delete_tick or math.huge) then
			local belongs=deadGroupVehicleIsPresentInGroup(id,record.group_id)
			if belongs==false then
				dropDeadGroupVehicle(record,id)
			elseif belongs==true then
				record.unresolved_vehicle_ids[key]=nil
				markExplicitDespawn(record.group_id,{id},false)
				local ok,result=true,server.despawnVehicle(id,true)
				record.requested_vehicle_ids[key]={at_ms=now_ms,accepted=ok and result~=false}
				record.cleanup_notice_ticks[key]=nil
				if not ok or result==false then clearExplicitDespawnVehicle(id) end
			else
				record.unresolved_vehicle_ids[key]=true
			end
		end
	end
end

local function requestDeadGroupFinalDelete(record,now_ms,allow_delete)
	ensureDeadGroupRecordMaps(record)
	local ids,native_ok=collectDeadGroupMembers(record)
	if #ids==0 then
		local group_ids,group_ok=safeGetVehicleGroup(record.group_id)
		if group_ok and #group_ids==0 then return true end
		return false
	end
	queueDeadGroupCleanupNotices(record,ids,now_ms)
	if not allow_delete then return false end
	local previous_request=record.group_delete_requested
	if previous_request and now_ms-(previous_request.at_ms or 0)<1000 then return false end
	if native_ok then
		-- Re-read membership immediately before the group operation. IDs discovered
		-- during the notice window receive their own full delay.
		local current_ids,current_ok=safeGetVehicleGroup(record.group_id)
		if current_ok then
			local current,unique={},{ }
			for _,id in ipairs(current_ids) do addUniqueVehicleId(current,unique,id) end
			refreshDeadGroupPresence(record)
			queueDeadGroupCleanupNotices(record,current,now_ms)
			if #current==0 then return true end
			local current_tick=g_game_tick_serial or 0
			for _,id in ipairs(current) do
				local notice=record.cleanup_notice_ticks[tostring(id)]
				if type(notice)~='table' or current_tick<(notice.delete_tick or math.huge) then return false end
			end
			markExplicitDespawn(record.group_id,current,true)
			local ok,result=true,server.despawnVehicleGroup(record.group_id,true)
			local accepted=ok and result~=false
			record.group_delete_requested={at_ms=now_ms,accepted=accepted}
			if accepted then
				for _,id in ipairs(current) do record.cleanup_notice_ticks[tostring(id)]=nil end
			else
				for _,id in ipairs(current) do clearExplicitDespawnVehicle(id) end
				requestDeadGroupVehicleDeletes(record,current,now_ms,false,true)
			end
			return accepted
		end
	end
	requestDeadGroupVehicleDeletes(record,ids,now_ms,false,true)
	return false
end

-- 試合中だけでなく、再読込で待機状態に戻ったあとも、復元した撃破グループの後処理を進める。
function shouldUpdateDeadGroups()
	return g_in_game or next(g_dead_groups or {})~=nil
end

function updateDeadGroups()
	local current_tick=g_game_tick_serial or 0
	for _,record in pairs(g_dead_groups or {}) do
		ensureDeadGroupRecordMaps(record)
		if record.near_due_tick==nil then record.near_due_tick=current_tick+(record.near_remaining_ticks or 60) end
		record.near_remaining_ticks=math.max(record.near_due_tick-current_tick,0)
	end
	if not g_savedata.gc_vehicle then return end
	local now_ms=type(server.getTimeMillisec)=='function' and server.getTimeMillisec() or nil
	if type(now_ms)~='number' then now_ms=(g_game_tick_serial or 0)*1000/60 end
	for group_key,record in pairs(g_dead_groups or {}) do
		if not record.finish_pending and not deadGroupHasLiveLink(record) then
			local presence_ok=refreshDeadGroupPresence(record)
			local parent_key=tostring(record.parent_id)
			if record.parent_id and record.vehicle_ids[parent_key] then
				rememberGroupParentPosition(record.group_id,record.parent_id)
			end
			trackDeadGroupMissing(record,presence_ok)
			if presence_ok and not next(record.vehicle_ids or {}) then
				removeDeadGroupRecord(group_key,record)
				clearGroupParentIfEmpty(record.group_id)
			elseif isDeadGroupGone(record,presence_ok) then
				removeDeadGroupRecord(group_key,record)
				clearGroupParentIfEmpty(record.group_id)
			else
				local near_due=current_tick>=(record.near_due_tick or math.huge)
				local near_notice_due=current_tick>=(record.near_due_tick or math.huge)-g_cleanup_notice_ticks
				local expired=now_ms>=(record.deadline_ms or math.huge)
				if expired then
					requestDeadGroupFinalDelete(record,now_ms,true)
				else
					if not record.parent_position then
						if near_notice_due then requestDeadGroupFinalDelete(record,now_ms,near_due) end
					elseif near_notice_due then
						local retry_ids={}
						local classify_parent=record.parent_position or getRememberedGroupParentPosition(record.group_id)
						if record.parent_id and record.vehicle_ids[parent_key] then
							local current_parent,position_ok=rememberGroupParentPosition(record.group_id,record.parent_id)
							if position_ok then classify_parent=current_parent end
						end
						for id in pairs(record.vehicle_ids or {}) do
							local vehicle_id=tonumber(id) or id
							classifyDeadGroupVehicle(record,vehicle_id,classify_parent,true)
							local request=record.requested_vehicle_ids[tostring(id)]
							if record.near_vehicle_ids[tostring(id)] and (not request or now_ms-(request.at_ms or 0)>=1000) then
								retry_ids[#retry_ids+1]=vehicle_id
							end
						end
						requestDeadGroupVehicleDeletes(record,retry_ids,now_ms,presence_ok,near_due)
					end
				end
				if not expired and now_ms>=(record.deadline_ms or math.huge)-g_cleanup_notice_ticks*1000/60 then
					requestDeadGroupFinalDelete(record,now_ms,false)
				end
			end
		end
	end
end

function noteDeadGroupVehicleDespawn(vehicle_id,group_id)
	local id=normalizeVehicleId(vehicle_id)
	local group_key=deadGroupKey(group_id)
	if not id then return end
	local record=group_key and g_dead_groups[group_key]
	if not record then
		for key,candidate in pairs(g_dead_groups or {}) do
			if candidate.vehicle_ids and candidate.vehicle_ids[tostring(id)] then
				group_key,record=key,candidate
				break
			end
		end
	end
	if record then
		ensureDeadGroupRecordMaps(record)
		record.vehicle_ids[tostring(id)]=nil
		record.near_vehicle_ids[tostring(id)]=nil
		record.far_vehicle_ids[tostring(id)]=nil
		record.unresolved_vehicle_ids[tostring(id)]=nil
		record.classified_vehicle_ids[tostring(id)]=nil
		record.requested_vehicle_ids[tostring(id)]=nil
		record.cleanup_notice_ticks[tostring(id)]=nil
		ciwsInvalidateFriendlies()
	end
	clearExplicitDespawnVehicle(id)
end

function forgetVehicleFromOtherDeadGroups(vehicle_id,group_id)
	local id=normalizeVehicleId(vehicle_id)
	if not id or group_id==nil then return end
	for _,record in pairs(g_dead_groups or {}) do
		if deadGroupKey(record.group_id)~=deadGroupKey(group_id)
			and record.vehicle_ids and record.vehicle_ids[tostring(id)] then
			local members=g_group_members[deadGroupKey(record.group_id)]
			if members then members[tostring(id)]=nil end
			noteDeadGroupVehicleDespawn(id,record.group_id)
		end
	end
end

function cleanupDeadGroupsForFinish()
	local ids,seen={},{ }
	for group_key,record in pairs(g_dead_groups or {}) do
		ensureDeadGroupRecordMaps(record)
		record.finish_pending=true
		local members=collectDeadGroupMembers(record)
		for _,id in ipairs(members) do addUniqueVehicleId(ids,seen,id) end
	end
	ciwsInvalidateFriendlies()
	return ids
end

local function hasExplicitDespawnForDeadGroup(record)
	local group_key=deadGroupKey(record.group_id)
	if group_key and g_explicit_despawn_groups[group_key] then return true end
	for id in pairs(record.vehicle_ids or {}) do
		local operation=g_explicit_despawn_vehicles[tostring(id)]
		if operation and (operation.group_id==nil or deadGroupKey(operation.group_id)==group_key) then return true end
	end
	return false
end

-- getVehicleGroup が失敗し続けたら、グループは消えたとみなす tick 数（1 秒）。明示削除の再試行（g_explicit_despawn_retry_limit=60）と合わせてある。
DEAD_GROUP_GONE_TICKS=60
-- 失敗が DEAD_GROUP_GONE_TICKS を超えても、読み込み前などで確定できない車両が残る記録は捨てない。その記録の探索（総当たり）は、この tick おきに間引く。
DEAD_GROUP_RETRY_TICKS=30

-- getVehicleGroup が失敗した連続 tick 数を数える。確認できたら 0 に戻す（nil）。
function trackDeadGroupMissing(record,presence_ok)
	if presence_ok then
		record.group_missing_ticks=nil
	else
		record.group_missing_ticks=(record.group_missing_ticks or 0)+1
	end
end

-- グループがゲーム側にもう無く、メンバーとして覚えている車両も無い記録か。
-- 以前は、グループが消えると getVehicleGroup が失敗し続けて presence_ok が偽のままになり、記録が残って毎 tick、
-- g_ciws_contacts・g_vehicles の全件を総当たりで探索していた（onTick が約 18 ms）。
function isDeadGroupGone(record,presence_ok)
	return not presence_ok and (record.group_missing_ticks or 0)>=DEAD_GROUP_GONE_TICKS and not next(record.vehicle_ids or {})
end

function processPendingFinishedDeadGroups()
	local now_ms=type(server.getTimeMillisec)=='function' and server.getTimeMillisec() or nil
	if type(now_ms)~='number' then now_ms=(g_game_tick_serial or 0)*1000/60 end
	for group_key,record in pairs(g_dead_groups or {}) do
		if record.finish_pending then
			ensureDeadGroupRecordMaps(record)
			local presence_ok=refreshDeadGroupPresence(record)
			trackDeadGroupMissing(record,presence_ok)
			if not presence_ok and record.group_missing_ticks>DEAD_GROUP_GONE_TICKS and record.group_missing_ticks%DEAD_GROUP_RETRY_TICKS~=0 then
				-- 持ち主を確定できない車両が残る記録。重い探索は DEAD_GROUP_RETRY_TICKS tick に 1 回に間引く。
			elseif presence_ok and not next(record.vehicle_ids) then
				removeDeadGroupRecord(group_key,record)
				clearGroupParentIfEmpty(record.group_id)
			else
				local ids=collectDeadGroupMembers(record)
				-- 捨てるのは「メンバーとして覚えている車両が 1 台も無い」ときだけ。getVehicleData が確定できなかった車両
				-- （読み込み前など。collectDeadGroupMembers は unresolved として record.vehicle_ids に残す）がいるうちは捨てない。
				if #ids==0 and isDeadGroupGone(record,presence_ok) then
					removeDeadGroupRecord(group_key,record)
					clearGroupParentIfEmpty(record.group_id)
				elseif not hasExplicitDespawnForDeadGroup(record) then
					requestDeadGroupFinalDelete(record,now_ms,true)
				end
				if #ids==0 and presence_ok then
					removeDeadGroupRecord(group_key,record)
					clearGroupParentIfEmpty(record.group_id)
				end
			end
		end
	end
end

function isDeadGroupVehicle(vehicle_id,group_id)
	local id_key=vehicleIdKey(vehicle_id)
	if group_id==nil and id_key then
		local data,is_success
		if type(server.getVehicleData)=='function' then
			local ok,result,success=true,server.getVehicleData(vehicle_id)
			if ok then data,is_success=result,success end
		end
		if is_success==true and data then group_id=data.group_id end
	end
	local explicit=id_key and g_explicit_despawn_vehicles[id_key]
	if explicit and (group_id==nil or explicit.group_id==nil or deadGroupKey(explicit.group_id)==deadGroupKey(group_id)) then return true end
	if group_id~=nil and g_explicit_despawn_groups[deadGroupKey(group_id)] then return true end
	for _,record in pairs(g_dead_groups or {}) do
		local same_group=group_id==nil or deadGroupKey(record.group_id)==deadGroupKey(group_id)
		if same_group and ((id_key and record.vehicle_ids and record.vehicle_ids[id_key])
			or (group_id~=nil and deadGroupKey(record.group_id)==deadGroupKey(group_id))) then
			return true,record
		end
	end
	return false
end

function clearGroupParentIfEmpty(group_id)
	local group_key=deadGroupKey(group_id)
	if not group_key then return false end
	local ids,native_ok=safeGetVehicleGroup(group_id)
	if native_ok and #ids>0 then
		local members={}
		for _,id in ipairs(ids) do members[tostring(id)]=true end
		g_group_members[group_key]=members
		return false
	end
	if not native_ok then
		local members=g_group_members[group_key] or {}
		if next(members) then return false end
		for id,contact in pairs(g_ciws_contacts or {}) do
			if deadGroupKey(contact.group_id)==group_key then return false end
		end
		for _,vehicle in ipairs(g_vehicles or {}) do
			if deadGroupKey(vehicle.group_id)==group_key then return false end
		end
	end
	g_group_members[group_key]=nil
	g_group_parents[group_key]=nil
	g_group_parents[group_id]=nil
	g_group_parent_positions[group_key]=nil
	if g_savedata then
		if g_savedata.group_parents then g_savedata.group_parents[group_key]=nil;g_savedata.group_parents[group_id]=nil end
		if g_savedata.group_parent_positions then g_savedata.group_parent_positions[group_key]=nil end
	end
	return true
end

function reconcileDeadGroupReuse(group_id,vehicle_id)
	local group_key=deadGroupKey(group_id)
	local record=group_key and g_dead_groups[group_key]
	if not record then return false end
	local native_ids,native_ok=safeGetVehicleGroup(group_id)
	local current={}
	if native_ok then
		for _,id in ipairs(native_ids) do current[tostring(id)]=true end
	else
		local unknown=not next(record.vehicle_ids or {})
		for id in pairs(record.vehicle_ids or {}) do
			local belongs=isVehicleConfirmedInGroup(id,group_id)
			if belongs==true then
				current[tostring(id)]=true
			elseif belongs==nil then
				unknown=true
			end
		end
		if unknown then return true end
		if isVehicleConfirmedInGroup(vehicle_id,group_id)==true then current[tostring(vehicle_id)]=true end
	end
	local old_member_still_present=false
	for id in pairs(record.vehicle_ids or {}) do
		if id~=tostring(vehicle_id) and current[tostring(id)] then old_member_still_present=true;break end
	end
	if old_member_still_present then
		record.vehicle_ids=current
		g_group_members[group_key]=current
		return true
	end
	removeDeadGroupRecord(group_key,record)
	g_group_parents[group_key]=nil
	g_group_parent_positions[group_key]=nil
	g_group_members[group_key]=current
	if g_savedata then
		if g_savedata.group_parents then g_savedata.group_parents[group_key]=nil end
		if g_savedata.group_parent_positions then g_savedata.group_parent_positions[group_key]=nil end
	end
	return false
end

function addDeadGroupFriendlyVehicles(team,friendly)
	if not team then return friendly end
	for _,record in pairs(g_dead_groups or {}) do
		if record.team==team and not record.finish_pending then
			for id in pairs(record.vehicle_ids or {}) do
				local vehicle_id=tonumber(id) or id
				local contact=g_ciws_contacts[vehicle_id]
				if not contact or deadGroupKey(contact.group_id)==deadGroupKey(record.group_id) then friendly[vehicle_id]=true end
			end
			for id,contact in pairs(g_ciws_contacts or {}) do
				if deadGroupKey(contact.group_id)==deadGroupKey(record.group_id) then friendly[id]=true end
			end
		end
	end
	return friendly
end

function clearDebugVehicle(vehicle_id)
	local debug_player=g_debug_vehicle_players[vehicle_id]
	if not debug_player then return end

	unregisterPopup(debug_player.popup_name)
	g_debug_vehicle_ids[vehicle_id]=nil
	g_debug_vehicle_players[vehicle_id]=nil
	g_team_status_dirty=true
	ciwsInvalidateFriendlies()
	g_player_status_dirty=true
	-- 擬似プレイヤーが生存者の数から外れるので、勝敗判定をやり直す。
	if g_in_game then g_finish_dirty=true end
end

-- debug1 用: 実プレイヤーを g_players に追加せず、車両だけを試合管理へ参加させる。
-- 実プレイヤーが乗っている車両は対象外にする。
function isVehicleOccupiedByPlayer(vehicle_id)
	for _,player in pairs(g_players) do
		if player.vehicle_id==vehicle_id then
			return true
		end
	end

	local component_data,is_success=server.getVehicleComponents(vehicle_id)
	if not is_success or not component_data then return false end
	for _,character_id in ipairs(component_data.characters or {}) do
		if findPeerIdByCharacterId(character_id) then
			return true
		end
	end
	return false
end

local debug_player_name_bases={
	'AoiKaze',
	'Mizuki',
	'HarborFox',
	'SkyLynx',
	'NavyManta',
	'SoraKite',
	'AquaRaven',
	'BlueOrbit',
}

function getDebugPlayerName(vehicle_id)
	local base=debug_player_name_bases[vehicle_id%#debug_player_name_bases+1]
	return base..string.format('%03d', vehicle_id%1000)
end

function debugJoinVehicle(vehicle_id)
	vehicle_id=vehicle_id//1|0
	if isDeadGroupVehicle(vehicle_id) then return 'blocked' end
	local dead_data,dead_data_ok=server.getVehicleData(vehicle_id)
	if dead_data_ok and dead_data and isDeadGroupVehicle(vehicle_id,dead_data.group_id) then return 'blocked' end
	if isVehicleOccupiedByPlayer(vehicle_id) then
		clearDebugVehicle(vehicle_id)
		return 'occupied'
	end

	-- 未ロード車両は onVehicleLoad で再試行する。
	g_debug_vehicle_ids[vehicle_id]=true
	local player=g_debug_vehicle_players[vehicle_id]
	if not player then
		local name=getDebugPlayerName(vehicle_id)
		player={
			id=-1,
			name=name,
			trimmed_name=trim(name),
			team='BLUE',
			alive=true,
			ready=true,
			vehicle_id=vehicle_id,
			popup_name='debug_vehicle_status_'..vehicle_id,
			is_debug_vehicle_player=true,
		}
		g_debug_vehicle_players[vehicle_id]=player
	end

	local vehicle=registerVehicle(vehicle_id, player)
	if not vehicle then
		return 'pending'
	end

	vehicle.player=player
	player.vehicle_id=vehicle_id
	if g_has_webmap then
		bindVehicleTeamToWebMap(vehicle_id, 'BLUE')
	end
	g_team_status_dirty=true
	ciwsInvalidateFriendlies()
	g_player_status_dirty=true
	return 'assigned'
end

function debugJoinAllVehicles()
	local vehicle_ids={}
	for vehicle_id in pairs(g_vehicle_owners) do vehicle_ids[vehicle_id]=true end
	for _,vehicle in ipairs(g_vehicles) do vehicle_ids[vehicle.vehicle_id]=true end

	local assigned,occupied,pending=0,0,0
	for vehicle_id in pairs(vehicle_ids) do
		local result=debugJoinVehicle(vehicle_id)
		if result=='assigned' then
			assigned=assigned+1
		elseif result=='occupied' then
			occupied=occupied+1
		else
			pending=pending+1
		end
	end
	return assigned,occupied,pending
end

function registerVehicle(vehicle_id,player)
	local known_group_id
	if type(server.getVehicleData)=='function' then
		local ok,data,is_success=true,server.getVehicleData(vehicle_id)
		if ok and is_success and data then known_group_id=data.group_id end
	end
	local known=findVehicle(vehicle_id)
	local known_contact=g_ciws_contacts and g_ciws_contacts[vehicle_id]
	known_group_id=known_group_id or (known and known.group_id) or (known_contact and known_contact.group_id)
	if isDeadGroupVehicle(vehicle_id,known_group_id) then return nil end
	ciwsInvalidateFriendlies()
	-- 実プレイヤーが乗った場合は、debug1 の擬似プレイヤーを必ず解除する。
	if not player.is_debug_vehicle_player then
		clearDebugVehicle(vehicle_id)
	end
	--まずは既存のプレイヤーのビークルIDを解除する
	if player.vehicle_id and player.vehicle_id>=0 then
		local old_vehicle = findVehicle(player.vehicle_id)
		if old_vehicle then
			old_vehicle.player = nil
		end
	end
	local vehicle=findVehicle(vehicle_id)
	if vehicle then
		--既に存在している場合はプレイヤーを更新する。
		vehicle.player=player
		-- 再着席で所有者が変わる場合も、VIP の HP 倍率を反映する。
		if vehicle.alive then
			setVehicleMaxHp(vehicle, getVehicleMaxHp(vehicle))
		end
		return vehicle
	end

	local data,is_success=server.getVehicleData(vehicle_id)
	if not is_success then return end
	if isDeadGroupVehicle(vehicle_id,data and data.group_id) then return end
	local component_data,is_success=server.getVehicleComponents(vehicle_id)
	if not is_success then return end

	-- シートのない車両は登録しない
	if #component_data.components.seats < 1 then return end
	rememberGroupVehicle(data.group_id,vehicle_id)

	if not player.is_debug_vehicle_player then
		debugAnnounce("Vehicle registered. Voxels:"..tostring(component_data.voxels//1|0), player.id)
	end

	local name=data.name=='' and 'Vehicle' or data.name
	vehicle={
		vehicle_id=vehicle_id,
		group_id=data.group_id,
		alive=true,
		ammo={
			mg=g_savedata.ammo_mg//1|0,
			la=g_savedata.ammo_la//1|0,
			ra=g_savedata.ammo_ra//1|0,
			ha=g_savedata.ammo_ha//1|0,
			bs=g_savedata.ammo_bs//1|0,
			as=g_savedata.ammo_as//1|0,
		},
		gc_time=60,
		damage_in_frame=0,
		damage_popup_shake_v=0,
		damage_popup_shake_h=0,
		-- per-player popup ids: { [peer_id] = map_id }
		popup_ids = {},
		damage_popup_time_team=0,
		damage_popup_time_other=0,
		damage_popup_value_team=0,
		damage_popup_value_other=0,
		damage_popup_trans={},
		name=name,
		trimmed_name=trim(name),
		player=player,--本来ならplayer_idのみを保持するべきだが、ここではplayerオブジェクトを直接保持することで、プレイヤーの情報にアクセスしやすくしている。参照渡しなので、playerオブジェクトが更新されるとvehicle.playerも更新される。
		component_data=component_data,
	}

	local vehicle_hp=getVehicleMaxHp(vehicle)
	setVehicleMaxHp(vehicle, vehicle_hp)

	table.insert(g_vehicles, vehicle)
	return vehicle
end
function getVehicleMaxHp(vehicle)
	local vehicle_hp=g_savedata.vehicle_hp
	if g_savedata.adaptive_hp then
		local estimated_hp=vehicle.component_data.voxels*g_savedata.hp_per_voxel
		if g_savedata.hp_step>0 then
			estimated_hp=(estimated_hp//g_savedata.hp_step)*g_savedata.hp_step
		end

		vehicle_hp = math.max(math.min(estimated_hp ,vehicle_hp), g_savedata.min_hp)
	end
	if isVipPlayer(vehicle.player) then
		vehicle_hp=vehicle_hp*g_savedata.vip_hp_multiplier
	end

	return math.max(vehicle_hp//1|0,1)
end

function refreshVehicleHpForSteamId(steam_id)
	if not steam_id then return 0 end
	local updated=0
	for _,vehicle in ipairs(g_vehicles) do
		if vehicle.alive and getPlayerSteamIdFromPlayer(vehicle.player)==steam_id then
			setVehicleMaxHp(vehicle, getVehicleMaxHp(vehicle))
			updated=updated+1
		end
	end
	return updated
end

function refreshVipVehicleHp()
	return refreshVehicleHpForSteamId(g_vip.steam_id)
end
--max_hpは必ずここで設定すること
function setVehicleMaxHp(vehicle, max_hp)
	-- 試合中の既存車両は、最大HPの再計算で回復させない。
	-- 最大HPが現在HPを下回った場合だけ、新しい上限まで切り詰める。
	if g_in_game and vehicle.hp~=nil then
		vehicle.hp=math.min(vehicle.hp, max_hp)
	else
		vehicle.hp=max_hp
	end
	vehicle.max_hp=max_hp
	if g_has_webmap then
    	--WebMapAddonに最大HPを設定する
    	local cmd = '?wm max_hp '..vehicle.max_hp..' '..vehicle.vehicle_id
    	server.command(cmd)
    end
end

function unregisterVehicle(vehicle_id)
	ciwsInvalidateFriendlies()
	local vehicle,index=findVehicle(vehicle_id)
	if not vehicle then return end
	table.remove(g_vehicles,index)
	-- remove per-player popups (new popup_ids) and fallback old popup_id
	if vehicle.popup_ids then
		for pid, mid in pairs(vehicle.popup_ids) do
			server.removeMapID(-1, mid)
		end
	end
	if vehicle.popup_id then
		server.removeMapID(-1, vehicle.popup_id)
	end

	-- WebMapAddon
	if g_has_webmap then
		g_webmap_bindings[vehicle_id]=nil
	end

	for peer_id,player in pairs(g_players) do
		if player.vehicle_id==vehicle_id then
			player.vehicle_id=-1
			if g_in_game then
				kill(peer_id)
			end
		end
	end

	g_player_status_dirty=true
end

function reregisterVehicles()
	local updated_vehicle_count=0
	for i=1,#g_vehicles do
		local vehicle=g_vehicles[i]
		if vehicle.alive then
			local vehicle_hp=getVehicleMaxHp(vehicle)
			setVehicleMaxHp(vehicle, vehicle_hp)

			--vehicle.remain_ammo=g_savedata.supply_ammo//1|0

			g_player_status_dirty=true
			updated_vehicle_count = updated_vehicle_count + 1
		end
	end
	return updated_vehicle_count
end

function updateVehicle(vehicle)
	if not vehicle.alive then
		if isDeadGroupVehicle(vehicle.vehicle_id,vehicle.group_id) then return end
		if vehicle.gc_time>0 then
			vehicle.gc_time=vehicle.gc_time-1
		elseif g_savedata.gc_vehicle then
			plannedDespawnVehicleGroup(vehicle.group_id,{vehicle.vehicle_id})
		end
		return
	end

	local vehicle_id=vehicle.vehicle_id
	local death_reason
	-- 乗り換えで vehicle.player が外れても撃破表示に名前を使えるよう、最後の所有者名を覚える。
	if vehicle.player and vehicle.player.name then vehicle.last_player_name=vehicle.player.name end

	if vehicle.damage_in_frame>0 then
		local damage_in_frame=math.min(vehicle.damage_in_frame, g_savedata.max_damage)//1|0

		if g_in_game and vehicle.hp then
			vehicle.hp=math.max(vehicle.hp-damage_in_frame, 0)//1|0
			g_player_status_dirty=true

			if vehicle.hp==0 then
				vehicle.alive=false
				death_reason='hp_zero'
			end

			for peer_id,player in pairs(g_players) do
				if player.vehicle_id==vehicle_id then
					local popup=findPopup(player.popup_name)
					if popup then
						popup.shake=17
					end
				end
			end
		end

		if g_savedata.damage_popup then

			if vehicle.damage_popup_time_team<=0 then
				vehicle.damage_popup_value_team=damage_in_frame
			else
				vehicle.damage_popup_value_team=vehicle.damage_popup_value_team+damage_in_frame
			end
			vehicle.damage_popup_time_team = 180

			if vehicle.damage_popup_time_other<=0 then
				vehicle.damage_popup_value_other=damage_in_frame
			else
				vehicle.damage_popup_value_other=vehicle.damage_popup_value_other+damage_in_frame
			end
			vehicle.damage_popup_time_other = 120
		end
	else
		if vehicle.damage_popup_time_team>0 then
			vehicle.damage_popup_time_team=vehicle.damage_popup_time_team-1
		end
		if vehicle.damage_popup_time_other>0 then
			vehicle.damage_popup_time_other=vehicle.damage_popup_time_other-1
		end
	end

	vehicle.damage_popup_trans=server.getVehiclePos(vehicle_id)
	if vehicle_id==getParentID(vehicle.group_id,vehicle_id) then
		rememberGroupParentPosition(vehicle.group_id,vehicle_id,vehicle.damage_popup_trans)
	end
	local popup_trans=vehicle.damage_popup_trans
	if popup_trans then
		local has_damage_popup_team = vehicle.damage_popup_time_team>0 and vehicle.damage_popup_value_team>=g_savedata.min_damage_popup
		local has_damage_popup_other = vehicle.damage_popup_time_other>0 and vehicle.damage_popup_value_other>=g_savedata.min_damage_popup
		local owner_player=vehicle.player
		local sv_players=server.getPlayers()
		if not vehicle.popup_ids then vehicle.popup_ids = {} end
		if has_damage_popup_team then
			if vehicle.damage_popup_time_team % 8 == 0 then
				vehicle.damage_popup_shake_h=math.random(-1,1)*3
				vehicle.damage_popup_shake_v=math.random(-1,1)*3
			end
		end
		for i,sv_player in ipairs(sv_players) do
			local is_show=false
			local text=''
			local shake_h = 0
			local shake_v = 0
			if owner_player and owner_player.team then
				local other_player=g_players[sv_player.id]
				--自チームは常に表示、但し自分は表示しない
				local is_team_member = other_player and other_player.team==owner_player.team and owner_player ~= other_player
				local has_damage_popup = is_team_member and has_damage_popup_team or has_damage_popup_other

				local distance = 0
				if is_team_member then
					--自分と相手の距離を計算する
					local other_player_trans, is_success =server.getPlayerPos(sv_player.id)
					if is_success then
						local other_player_x, other_player_y, other_player_z = matrix.position(other_player_trans)
						local vehicle_x, vehicle_y, vehicle_z = matrix.position(popup_trans)
						distance = (math.sqrt((vehicle_x - other_player_x)^2 + (vehicle_y - other_player_y)^2 + (vehicle_z - other_player_z)^2))/1000
					end
					local name_text = trim(owner_player.name,600)..'|'.. string.format('%.1f',distance)

					text = name_text
					is_show = true
				end
				if has_damage_popup then
					--ダメージpopupの場合は、全員にダメージ表示、自チームは名前も表示する
					-- メージtextを作成、前方にはダメージ量　後方には残りのHPの割合%を表示する
					local damage_text=""
					local hp_percent = math.floor(vehicle.hp and math.floor(vehicle.hp / vehicle.max_hp * 100) or 0)
					if is_team_member then
						text = text..'\n'
						--チームメンバーの場合shakeさせる
						shake_h = distance*vehicle.damage_popup_shake_h
						shake_v = distance*vehicle.damage_popup_shake_v
						damage_text = tostring(vehicle.damage_popup_value_team)..'|'..hp_percent..'%'
					else
						damage_text = tostring(vehicle.damage_popup_value_other)..'|'..hp_percent..'%'
					end
					text = text ..damage_text
					is_show=true
				end
				-- ?mm popup_hide か WebMapOverlay で隠している閲覧者には、味方車両のポップアップ（名前・距離・ダメージ）を出さない。
				if is_team_member and (g_popup_hide_peers[sv_player.id] or isOverlayHidingPopups(sv_player.id)) then
					text=''
					is_show=false
				end
			end
			local popup_height = calcPopupHeight(sv_player.id, vehicle_id)
			local pmap_id = vehicle.popup_ids[sv_player.id]
			if not pmap_id then
				pmap_id = server.getMapID()
				vehicle.popup_ids[sv_player.id] = pmap_id
			end
			server.setPopup(sv_player.id, pmap_id, text, is_show, text, 0+shake_h, popup_height+shake_v, 0+shake_h, g_savedata.damage_popup_distance, vehicle_id)
			local vehicle_trans=server.getVehiclePos(vehicle_id)
			--local x,y,z=matrix.position(vehicle_trans)

			--server.setPopup(sv_player.id, vehicle.popup_id, text, is_show, text, x,y,z, g_savedata.damage_popup_distance)
		end
	end

	vehicle.damage_in_frame=0

	if g_savedata.sunk_depth>0 then
		local position,position_ok=safeGetVehiclePosition(vehicle_id)
		if position_ok and position.y<-g_savedata.sunk_depth then
			vehicle.alive=false
			death_reason=death_reason or 'sunk'
		end
	end

	if vehicle.alive then
		return
	end
	if g_in_game then
		beginDeadGroup(vehicle_id,vehicle.player and vehicle.player.team,death_reason or 'vehicle_destroyed',vehicle.group_id,nil,vehicle.player)
		-- debug1 の擬似プレイヤーの車両が撃破されたときも、勝敗判定を行う（擬似プレイヤーは kill() を通らないため）。
		if vehicle.player and vehicle.player.is_debug_vehicle_player then g_finish_dirty=true end
	end

	-- explode
	local vehicle_matrix, is_success=server.getVehiclePos(vehicle_id)
	if is_success then
		server.spawnExplosion(vehicle_matrix, 0.17)
	end

	-- kill
	for peer_id,player in pairs(g_players) do
		if player.vehicle_id==vehicle_id then
			-- force getout
			if not player.logged_out then
				local player_matrix, is_success=server.getPlayerPos(peer_id)
				if is_success then
					server.setPlayerPos(peer_id, player_matrix)
				end
			end

			player.vehicle_id=-1
			kill(peer_id,vehicle_id)
		end
	end

	server.setVehicleTooltip(vehicle_id, 'Destroyed')
	g_player_status_dirty=true

	-- 撃破表示: ビークルは約1秒で消えるので、位置を固定した popup を別に出す。
	if g_in_game and g_savedata.damage_popup and vehicle.last_player_name and is_success then
		g_destroy_popups[#g_destroy_popups+1]={
			pos=vehicle_matrix,
			text=vehicle.last_player_name..'\nDestroy!',
			time=180,
			ids={},
		}
	end
end

function updateDestroyPopups()
	if #g_destroy_popups==0 then return end
	local sv_players=server.getPlayers()
	for i=#g_destroy_popups,1,-1 do
		local popup=g_destroy_popups[i]
		popup.time=popup.time-1
		local x,y,z=matrix.position(popup.pos)
		for _,sv_player in ipairs(sv_players) do
			local peer_id=sv_player.id
			if not popup.ids[peer_id] then popup.ids[peer_id]=server.getMapID() end
			server.setPopup(peer_id, popup.ids[peer_id], popup.text, popup.time>0, popup.text, x, y+3, z, g_savedata.damage_popup_distance)
		end
		if popup.time<=0 then
			for peer_id,map_id in pairs(popup.ids) do server.removeMapID(peer_id, map_id) end
			table.remove(g_destroy_popups,i)
		end
	end
end

function clearDestroyPopups()
	for _,popup in ipairs(g_destroy_popups) do
		for peer_id,map_id in pairs(popup.ids) do server.removeMapID(peer_id, map_id) end
	end
	g_destroy_popups={}
end

-- WebMapAddon(Called from the Join/Shuffle/Sit event.)
function bindVehicleTeamToWebMap(vehicle_id, team)
	--server.announce("bindVehicleTeamToWebMap",0)
	if g_has_webmap==false then
		return
	end

	if not vehicle_id or vehicle_id<0 then
		return
	end

	local TEAM_COLOR_MAP = {
		red = "RED",
		blue = "BLUE",
		pink = "PINK",
		ylw = "YELLOW",
		standby = "YELLOW"
	}
	team = string.lower(team)
	local color = TEAM_COLOR_MAP[team]
	if not color then return end
	if g_webmap_bindings[vehicle_id]==color then return end
	g_webmap_bindings[vehicle_id]=color
	-- ?wm ct(WebMap_ChangeTeam)command
	local cmd = '?wm ct ' .. vehicle_id .. ' ' .. color
	-- WebMap 側の車両登録完了を待つため、次 tick で実行する。
	queueServerCommand(cmd, 1)

end

-- System Functions --

function updateTeamStatus()
	-- gen map
	local team_map={}
	local function addToTeam(player)
		local team_list=team_map[player.team]
		if not team_list then
			team_list={player}
			team_map[player.team]=team_list
		else
			table.insert(team_list, player)
		end
	end
    for _, player in pairs(g_players) do
        addToTeam(player)
    end
	-- debug1 の無人車両も左上の BLUE リストへ表示する。
    for vehicle_id, player in pairs(g_debug_vehicle_players) do
        local vehicle = findVehicle(vehicle_id)
        if vehicle and vehicle.player == player then
            addToTeam(player)
        end
    end

	-- remove
	local i=#g_team_stats
	while i>0 do
		local team_status=g_team_stats[i]
		if not team_map[team_status.name] then
			unregisterPopup(team_status.popup_name)
			table.remove(g_team_stats, i)
		end
		i=i-1
	end

	-- add
	for team_name,player_list in pairs(team_map) do
		local team_status,idx=registerTeamStatus(team_name)

		local popup_x=-1.04+idx*0.18
		local popup_y=0.9
		if g_savedata.player_status==1 then
			-- チーム名だけの1行表示を基準に、プレイヤーの追加行ごとに下げる。
			local extra_line_count=#player_list+(aircraftCarrierHpText(team_name) and 1 or 0)
			popup_y=popup_y-extra_line_count*0.019
		end
		registerPopup(team_status.popup_name, popup_x, popup_y)

		if g_savedata.player_status==0 then
			setPopup(team_status.popup_name, true, teamStatusTitle(team_name))
			for i,player in ipairs(player_list) do
				local player_popup_y=popup_y-i*0.19
				registerPopup(player.popup_name, popup_x, player_popup_y)
			end
		else
			for _,player in ipairs(player_list) do
				unregisterPopup(player.popup_name)
			end
		end
	end
end

function registerTeamStatus(name)
	for i,team_status in ipairs(g_team_stats) do
		if team_status.name==name then
			return team_status,i
		end
	end
	local popup_name='team_status_'..name
	registerPopup(popup_name, 0, 0)
	setPopup(popup_name, true, teamStatusTitle(name))
	local team_status={
		name=name,
		popup_name=popup_name,
	}
	table.insert(g_team_stats, team_status)
	return team_status,#g_team_stats
end

function updatePlayerStatus()
	if g_savedata.player_status==1 then
		local team_map={}
		local function addToTeam(player)
			if not team_map[player.team] then team_map[player.team]={} end
			table.insert(team_map[player.team], player)
		end
		for _,player in pairs(g_players) do
			addToTeam(player)
		end
		for vehicle_id,player in pairs(g_debug_vehicle_players) do
			local vehicle=findVehicle(vehicle_id)
			if vehicle and vehicle.player==player then
				addToTeam(player)
			end
		end

		for team_name,players in pairs(team_map) do
			table.sort(players, function(a,b) return a.name<b.name end)
			local lines={teamStatusTitle(team_name)}
			for _,player in ipairs(players) do
				lines[#lines+1]=playerToCompactStatusString(player)
			end
			setPopup('team_status_'..team_name, true, table.concat(lines, '\n'))
		end
		return
	end

	for _,player in pairs(g_players) do
		local vehicle
		if player.vehicle_id>=0 then
			vehicle=findVehicle(player.vehicle_id)
		end

		-- 接頭辞を含めて trim することで、PopupScreen の表示幅上限を超えないようにする。
		local display_name=isVipPlayer(player) and trim('[VIP]'..player.trimmed_name) or player.trimmed_name
		setPopup(player.popup_name, true, playerToString(display_name,player.alive,player.ready,vehicle,player.logged_out,player.awaiting_vehicle))
	end
	for vehicle_id,player in pairs(g_debug_vehicle_players) do
		local vehicle=findVehicle(vehicle_id)
		if vehicle and vehicle.player==player then
			setPopup(player.popup_name, true, playerToString(player.trimmed_name,player.alive,player.ready,vehicle))
		end
	end
end

function playerToCompactStatusString(player)
	local vehicle
	if player.vehicle_id>=0 then
		vehicle=findVehicle(player.vehicle_id)
	end

	local display_name=isVipPlayer(player) and '[VIP]'..player.trimmed_name or player.trimmed_name
	local hp_text='-----'
	if vehicle and vehicle.hp then
		hp_text=tostring(math.max(vehicle.hp//1|0, 0))
	end
	-- PopupScreen の横幅に収めるため、HP 5桁と区切り文字以外を名前に割り当てる。
	local name_max_width=1000-getWidth(string.byte('|'))-5*getWidth(string.byte('0'))
	return trimWithTruncationDot(display_name, name_max_width)..'|'..hp_text
end

function trimWithTruncationDot(str, max_width)
	if trim(str, max_width)==str then return str end
	local dot_width=getWidth(string.byte('.'))
	return trim(str, math.max(max_width-dot_width, 0))..'.'
end

function playerToString(name, alive, ready, vehicle, logged_out, awaiting_vehicle)
	local stat_text=not alive and 'Dead' or (logged_out and 'Logout' or (g_in_game and 'Alive' or (ready and 'Ready' or 'Wait')))
	if stat_text=='Alive' and (awaiting_vehicle or not vehicle or not vehicle.alive) then stat_text='Unlinked' end
	local vehicle_text=vehicle and string.format('\n%s\nHP:%.0f',vehicle.trimmed_name,vehicle.hp) or ''
	return name..'\nStat:'..stat_text..vehicle_text
end

function startCountdown(force, peer_id)
	if g_in_game or g_in_countdown then return end
	local ready=true
	local teams={}
	for peer_id,player in pairs(g_players) do
		ready=ready and player.ready
		teams[player.team]=true
	end
	if not ready then
		if force then
			announce('There is unready player(s).', peer_id)
		end
		return
	end

	local team_count=getTableCount(teams)
	if team_count<1 or (team_count<2 and not force) then
		if force then
			announce('There are not enough registered teams.', peer_id)
		end
		return
	end
	announce('Countdown start.', -1)
	clearReadyReminderPopup(-1)
	resetReadyReminderPopups()
	g_timer=300
	g_in_countdown=true
	g_player_status_dirty=true
end

function stopCountdown()
	if g_in_game or not g_in_countdown then return end
	announce('Countdown stop.', -1)
	setPopup('countdown', false)
	g_in_countdown=false
	g_player_status_dirty=true
end

function checkFinish()
	if not g_in_game then return end
	local team_aliver_counts={}
	local any=false
	local function countPlayer(player,alive)
		-- Logout は車両HP表示のために状態を保持するが、勝敗判定上は生存者ではない。
		-- VIP が撃破されたチーム、空母が撃沈された（HP 0）チームも、生存者数 0 として敗北扱いにする。
		local defeated_by_vip=g_vip.defeated_teams[player.team]
		local defeated=defeated_by_vip or isAircraftCarrierDestroyed(player.team)
		local add=alive and not player.awaiting_vehicle and not player.logged_out and not defeated and 1 or 0
		local count=team_aliver_counts[player.team]
		team_aliver_counts[player.team]=count and (count+add) or add
		any=true
	end
	for _,player in pairs(g_players) do
		countPlayer(player,player.alive)
	end
	-- debug1 の擬似プレイヤー（車両だけの BLUE）も、車両が生きている間は生存者として数える。
	-- 以前は数えなかったため、debug1 の車両だけでは試合の終了処理を確かめられなかった。
	for vehicle_id,player in pairs(g_debug_vehicle_players) do
		local vehicle=findVehicle(vehicle_id)
		if vehicle and vehicle.player==player then
			countPlayer(player,player.alive and vehicle.alive)
		end
	end
	if not any then
		finishGame(false)
		notify('Game End', 'No player. Game is interrupted.', 6, -1)
		return
	end
	local alive_team_count=0
	local alive_team_name=''
	for team_name,team_aliver_count in pairs(team_aliver_counts) do
		if team_aliver_count>0 then
			alive_team_count=alive_team_count+1
			alive_team_name=team_name
		end
	end
	if alive_team_count>1 then
		g_finish_due=nil
		return
	end

	-- 勝敗が決まっても、すぐには終了処理を行わず FINISH_DELAY_TICKS 待つ。その間も毎 tick 判定し直す。
	local now=g_game_tick_serial or 0
	if not g_finish_due then g_finish_due=now+FINISH_DELAY_TICKS end
	if now<g_finish_due then
		g_finish_dirty=true
		return
	end
	g_finish_due=nil

	finishGame(false)
	if alive_team_count==1 then
		notify('Game End', 'Team '..alive_team_name..' Win!', 9, -1)
	else
		notify('Game End', 'Draw Game!', 9, -1)
	end
	local win_team_name=alive_team_count==1 and alive_team_name or 'Draw'
	if g_has_webmap then
    	if g_savedata.game_mode_sjac then
			cmd = "?wm finish_SJAC " .. win_team_name
			server.command(cmd)
		else
			cmd = "?wm finish_SGAC " .. win_team_name
			server.command(cmd)
		end
	end
end

function startGame()
	g_finish_due=nil
	g_kill_counts={}
	g_kill_summary_due=nil
	g_in_game=true
	g_in_countdown=false
	g_pause=false
	g_auto_battle_state=nil
	g_player_status_dirty=true
	-- 空母 HP は試合ごとに最大値から始める。
	for _,state in pairs(getAircraftCarrierStates()) do
		if #state.vehicle_ids>0 then resetAircraftCarrierHp(state) end
	end
	g_timer=g_savedata.game_time*60*60//1|0
	g_battle_start_timer=g_timer
	g_center_radius_last_update=-1
	g_webmap_battle_area_last_signature=nil
	sendWebMapBattleArea(true)
	-- 前試合での VIP 撃破状態は持ち越さない。VIP 指定自体は維持する。
	g_vip.defeated_teams={}
	g_remind_interval=g_timer//4

	for _,player in pairs(g_players) do
		player.ready=false
	end

	setPopup('countdown', false)
	clearSupplies()
	setSettingsToBattle()
	generateIffFreqs()

	local settings=server.getGameSettings()
	announce('- Infinite Electric:'..tostring(settings.infinite_batteries), -1)
	announce('- Infinite Fuel:'..tostring(settings.infinite_fuel), -1)
	announce('- Infinite Ammo:'..tostring(settings.infinite_ammo), -1)
	announce('- Player Damage:'..tostring(settings.player_damage), -1)
	announce('- Disable Weapons:'..tostring(settings.ceasefire), -1)

	if g_has_webmap then
		--WebMapAddonに最大ダメージ量を通知
		cmd = "?wm max_damage " .. tostring(g_savedata.max_damage)
		server.command(cmd)

       	if g_savedata.game_mode_sjac then
	   		cmd = "?wm start_SJAC"
	   		server.command(cmd)
	   	else
	   		cmd = "?wm start_SGAC"
	   		server.command(cmd)
	   	end
	end
end

function finishGame(is_abort)
	local was_in_game=g_in_game
	g_finish_due=nil
	g_in_game=false
	g_in_countdown=false
	g_pause=false
	g_webmap_battle_area_visible=false
	g_player_status_dirty=true
	setPopup('game_time', false)

	for _,player in pairs(g_players) do
		player.awaiting_vehicle=false
	end

	for i,player in pairs(server.getPlayers()) do
		local peer_id=player.id
		local object_id, is_success=server.getPlayerCharacterID(peer_id)
		if is_success then
			server.reviveCharacter(object_id)
			server.setCharacterData(object_id, 100, false, false)
		end
	end

	if g_savedata.auto_standby then
		for _,p in pairs(g_players) do
			p.alive=true
			p.ready=false
		end
	end
	-- 試合終了後に残るログアウト情報は、次の試合へ持ち越さない。
	removeLoggedOutPlayers()

	setSettingsToStandby()
	if was_in_game then
		for _,state in pairs(getAircraftCarrierStates()) do
			if #state.vehicle_ids>0 then repairAircraftCarrier(state,true) end
		end
	end

	-- clear flag assignments unless caller requested to keep them
	if g_savedata.auto_battle then
		if not is_abort then
			clearFlagAssignments(false)
			scheduleAutoBattle(-1)
		else
			g_auto_battle_state=nil
		end
	end

	local cleanup_ids=cleanupDeadGroupsForFinish()
	for _,members in pairs(g_group_members or {}) do
		for id in pairs(members) do cleanup_ids[#cleanup_ids+1]=id end
	end
	for id in pairs(g_ciws_contacts or {}) do cleanup_ids[#cleanup_ids+1]=id end
	for _,vehicle in ipairs(g_vehicles or {}) do cleanup_ids[#cleanup_ids+1]=vehicle.vehicle_id end
	local finish_cleanup_delete_tick=(g_game_tick_serial or 0)+g_cleanup_notice_ticks+1
	for _,operation in ipairs(g_pending_explicit_despawns or {}) do
		if operation.pending then
			for id in pairs(operation.remaining or {}) do
				cleanup_ids[#cleanup_ids+1]=tonumber(id) or id
				operation.delete_ticks[id]=math.max(operation.delete_ticks[id] or 0,finish_cleanup_delete_tick)
			end
		end
	end
	notifyWebMapPlannedDespawn(cleanup_ids)
	for _,record in pairs(g_dead_groups or {}) do
		if record.finish_pending then
			local ids={}
			for id in pairs(record.vehicle_ids or {}) do ids[#ids+1]=tonumber(id) or id end
			queueDeadGroupCleanupNotices(record,ids,type(server.getTimeMillisec)=='function' and server.getTimeMillisec() or 0,true)
		end
	end
	queueServerCommand("?cleanup",g_cleanup_notice_ticks)
	-- 終了・中止・時間切れを含む全終了経路で表示を即時解除する。
	sendWebMapBattleArea(true)
	-- 試合が終わったら、プレイヤーごとのキル数を出す（0 キルは出さない）。中止のときは出さない。
	if was_in_game and not is_abort then
		g_kill_summary_due=(g_game_tick_serial or 0)+KILL_SUMMARY_DELAY_TICKS
	else
		g_kill_counts={}
	end
end

function setSettingsToBattle()
	server.setGameSetting('third_person', g_savedata.tps_enabled)
	server.setGameSetting('third_person_vehicle', g_savedata.tps_enabled)
	server.setGameSetting('show_name_plates', g_savedata.nameplate_enabled)
	server.setGameSetting('vehicle_damage', true)
	server.setGameSetting('player_damage', g_savedata.player_damage)
	server.setGameSetting('map_show_players', false)
	server.setGameSetting('map_show_vehicles', false)
	server.setGameSetting('infinite_fuel', false)
end

function setSettingsToStandby()
	server.setGameSetting('third_person', true)
	server.setGameSetting('third_person_vehicle', true)
	server.setGameSetting('show_name_plates', true)
	server.setGameSetting('vehicle_damage', false)
	server.setGameSetting('player_damage', false)
	server.setGameSetting('map_show_players', true)
    server.setGameSetting('map_show_vehicles', true)
    server.setGameSetting('infinite_ammo', true)
    server.setGameSetting('infinite_fuel', true)
end

-- UI

function registerPopup(name, x, y)
	local popup=findPopup(name)
	if popup then
		popup.x=x
		popup.y=y
		popup.is_dirty=true
		return
	end
	table.insert(g_popups, {
		name=name,
		x=x,
		y=y,
		ox=0,
		oy=0,
		shake=-1,
		ui_id=server.getMapID(),
		is_show=false,
		text='',
		is_dirty=true,
	})
end

function unregisterPopup(name)
	for i,popup in ipairs(g_popups) do
		if popup.name==name then
			server.removeMapID(-1, popup.ui_id)
			table.remove(g_popups, i)
			return
		end
	end
end

function findPopup(name)
	for i,popup in ipairs(g_popups) do
		if popup.name==name then
			return popup
		end
	end
end

function setPopup(name, is_show, text)
	local popup=findPopup(name)
	if not popup then return end
	if popup.is_show~=is_show then
		popup.is_show=is_show
		popup.is_dirty=true
	end
	if popup.text~=text then
		popup.text=text
		popup.is_dirty=true
	end
end

function clearReadyReminderPopup(peer_id)
	for _,name in ipairs(g_ready_popup_names) do
		local popup=findPopup(name)
		if popup then
			server.setPopupScreen(peer_id, popup.ui_id, popup.name, false, popup.text, popup.x, popup.y)
		end
	end
	if peer_id==-1 then
		g_ready_reminder_players={}
	else
		g_ready_reminder_players[peer_id]=nil
	end
end

function isReadyReminderEligible()
	if g_in_game or g_in_countdown then return false end
	local total_players=0
	local ready_players=0
	for _,player in pairs(g_players) do
		if player.alive and player.team then
			total_players=total_players+1
			if player.ready then ready_players=ready_players+1 end
		end
	end
	return total_players>0 and ready_players/total_players>=0.5
end

-- Ready 率低下などで催促の前提が崩れた場合だけ、表示中の催促を閉じる。
function clearReadyReminderIfIneligible()
	if not isReadyReminderEligible() and next(g_ready_reminder_players) then
		clearReadyReminderPopup(-1)
	end
end

-- 次の待機フェーズへ追加分を持ち越さないよう、Ready 催促を初期の 1 枚へ戻す。
function resetReadyReminderPopups()
	for i=#g_ready_popup_names,3,-1 do
		local name=g_ready_popup_names[i]
		local popup=findPopup(name)
		if popup then
			server.setPopupScreen(-1, popup.ui_id, popup.name, false, popup.text, popup.x, popup.y)
			unregisterPopup(name)
		end
		g_ready_popup_motion[name]=nil
		table.remove(g_ready_popup_names, i)
	end

	local popup=findPopup('are_you_ready')
	if popup then
		popup.x,popup.y=0,0
		g_ready_popup_motion[popup.name]={vx=0, vy=0}
	end
	g_ready_popup_collision_cooldowns={}
	g_ready_popup_add_timer=0
end

function addReadyReminderPopup()
	local popup_count=#g_ready_popup_names
	if popup_count>=g_ready_popup_max_count then return end

	local index=popup_count+1
	local name='are_you_ready_'..index
	local x,y,speed_x,speed_y
	if index==2 then
		-- 最初の追加分は中央から離れたランダム位置・向きで開始する。
		local angle=math.random()*math.pi*2
		x=math.cos(angle)*(0.52+math.random()*0.16)
		y=math.sin(angle)*(0.46+math.random()*0.16)
		local x_sign=x>=0 and 1 or -1
		local y_sign=y>=0 and 1 or -1
		speed_x=x_sign*(0.0050+math.random()*0.0030)
		speed_y=y_sign*(0.0045+math.random()*0.0030)
	else
		-- 以降は初期位置・方向をずらし、同じ軌道に重なりにくくする。
		local angle=(index-1)*2.39996323
		x=math.cos(angle)*0.62
		y=math.sin(angle)*0.56
		speed_x=0.0048+(index%3)*0.0011
		speed_y=0.0045+(index%4)*0.0009
		if index%2==0 then speed_x=-speed_x end
		if index%3==0 then speed_y=-speed_y end
	end

	registerPopup(name, x, y)
	local popup=findPopup(name)
	-- 通常ポップアップ用の全員向け更新は使わず、催促対象へ直接描画する。
	popup.is_dirty=false
	table.insert(g_ready_popup_names, name)
	g_ready_popup_motion[name]={vx=speed_x, vy=speed_y}
end

-- PopupScreen の座標は画面中央を 0 とするため、画面端を少し空けた範囲で反射させる。
-- 表示中のプレイヤーにだけ毎 tick 座標を送り、全員には表示しない。
function updateReadyReminderPopups()
	-- 表示確認中は Ready 状態・ゲーム状態にかかわらず、参加中の全員に表示する。
	if g_debug_force_ready_reminder then
		for peer_id,player in pairs(g_players) do
			if not player.logged_out then
				g_ready_reminder_players[peer_id]=true
			end
		end
	end
	if not next(g_ready_reminder_players) then
		g_ready_popup_add_timer=0
		return
	end

	-- Ready 再通知と同じ20秒ごとに、移動するポップアップを1枚ずつ追加する。
	if #g_ready_popup_names<g_ready_popup_max_count then
		g_ready_popup_add_timer=g_ready_popup_add_timer+1
		if g_ready_popup_add_timer>=1200 then
			g_ready_popup_add_timer=0
			addReadyReminderPopup()
		end
	end

	local ready_popups={}
	for _,name in ipairs(g_ready_popup_names) do
		local popup=findPopup(name)
		if popup then
			table.insert(ready_popups, popup)
		end
	end
	local min_x,max_x=-0.82,0.82
	local min_y,max_y=-0.78,0.78

	for _,popup in ipairs(ready_popups) do
		local motion=g_ready_popup_motion[popup.name]
		popup.x=popup.x+motion.vx
		popup.y=popup.y+motion.vy
		if popup.x<=min_x then
			popup.x=min_x
			motion.vx=math.abs(motion.vx)
		elseif popup.x>=max_x then
			popup.x=max_x
			motion.vx=-math.abs(motion.vx)
		end
		if popup.y<=min_y then
			popup.y=min_y
			motion.vy=math.abs(motion.vy)
		elseif popup.y>=max_y then
			popup.y=max_y
			motion.vy=-math.abs(motion.vy)
		end
	end

	-- 衝突時は速度を交換する。静止中の中央ポップアップには速度を渡し、
	-- 追加ポップアップも反射させることで、以降は 2 枚とも動かす。
	for pair_key,cooldown in pairs(g_ready_popup_collision_cooldowns) do
		if cooldown>1 then
			g_ready_popup_collision_cooldowns[pair_key]=cooldown-1
		else
			g_ready_popup_collision_cooldowns[pair_key]=nil
		end
	end
	for i=1,#ready_popups-1 do
		local popup1=ready_popups[i]
		local motion1=g_ready_popup_motion[popup1.name]
		for j=i+1,#ready_popups do
			local popup2=ready_popups[j]
			local motion2=g_ready_popup_motion[popup2.name]
			local pair_key=popup1.name..':'..popup2.name
			if not g_ready_popup_collision_cooldowns[pair_key] then
				local dx=popup1.x-popup2.x
				local dy=popup1.y-popup2.y
				local distance=math.sqrt(dx*dx+dy*dy)
				local collision_threshold=0.19
				if distance<collision_threshold then
					local normal_x,normal_y=1,0
					if distance>0.0001 then
						normal_x=dx/distance
						normal_y=dy/distance
					end
					local relative_x=motion1.vx-motion2.vx
					local relative_y=motion1.vy-motion2.vy
					if relative_x*normal_x+relative_y*normal_y<0 then
						if motion1.vx==0 and motion1.vy==0 then
							motion1.vx,motion1.vy=motion2.vx,motion2.vy
							motion2.vx=-motion2.vx
							motion2.vy=-motion2.vy
						else
							motion1.vx,motion2.vx=motion2.vx,motion1.vx
							motion1.vy,motion2.vy=motion2.vy,motion1.vy
						end
						local push=(collision_threshold-distance)/2
						popup1.x=popup1.x+normal_x*push
						popup1.y=popup1.y+normal_y*push
						popup2.x=popup2.x-normal_x*push
						popup2.y=popup2.y-normal_y*push
						g_ready_popup_collision_cooldowns[pair_key]=8
					end
				end
			end
		end
	end

	for peer_id in pairs(g_ready_reminder_players) do
		local player=g_players[peer_id]
		local should_hide=not player
		if not g_debug_force_ready_reminder then
			should_hide=should_hide or not player.alive or player.ready or g_in_game or g_in_countdown
		end
		if should_hide then
			clearReadyReminderPopup(peer_id)
		else
			for i,popup in ipairs(ready_popups) do
				local text=player.name..' are you ready?\n?mm ready  (?mm r)'
				server.setPopupScreen(peer_id, popup.ui_id, popup.name, true, text, popup.x, popup.y)
			end
		end
	end
end

function updatePopups()
	for i,popup in ipairs(g_popups) do
		local shake=popup.shake
		if shake>=0 then
			popup.shake=shake-1
			if shake%4==0 then
				popup.ox=(math.random()-0.5)*0.002*shake
				popup.oy=(math.random()-0.5)*0.002*shake
				popup.is_dirty=true
			end
		end
		if popup.is_dirty then
			popup.is_dirty=false
			server.setPopupScreen(-1, popup.ui_id, popup.name, popup.is_show, popup.text, popup.x+popup.ox, popup.y+popup.oy)
		end
	end
end

function clearPopups()
	for i,popup in ipairs(g_popups) do
		server.removeMapID(-1, popup.ui_id)
	end
	g_popups={}
end
function clearVehiclePopups()
	clearDestroyPopups()
	-- g_vehicles の中の vehicle.popup_ids を使って、全ての vehicle popup を消す
	for i,vehicle in ipairs(g_vehicles) do
		if vehicle.popup_ids then
			for pid, mid in pairs(vehicle.popup_ids) do
				server.removeMapID(-1, mid)
			end
			vehicle.popup_ids = {}
		elseif vehicle.popup_id then
			server.removeMapID(-1, vehicle.popup_id)
		end
	end
end

function clearCenterInfoPopups(peer_id)
	if peer_id then
		local popup_id = g_center_popup_ids[peer_id]
		if popup_id then server.removeMapID(peer_id, popup_id) end
		g_center_popup_ids[peer_id] = nil
		return
	end
	for pid, popup_id in pairs(g_center_popup_ids) do
		server.removeMapID(pid, popup_id)
	end
	g_center_popup_ids = {}
end

function formatCenterBoundaryTime(seconds)
	local total_seconds = math.max(0, math.ceil(seconds))
	return string.format('%02d:%02d', total_seconds // 60, total_seconds % 60)
end

-- Display per-player Center information 1000m above the Center flag.
function updateCenterInfoPopups()
	if g_savedata.game_mode_sjac or not g_in_game or (g_savedata.battle_mode or 0) ~= 1 then
		clearCenterInfoPopups()
		g_center_info_popup_update_timer=60
		return
	end

	local center_flag = g_savedata.flag_vehicles.CENTER
	if not center_flag then
		clearCenterInfoPopups()
		g_center_info_popup_update_timer=60
		return
	end

	-- 中央ビークル上の距離ポップアップは 60 ticks ごとに更新する。
	g_center_info_popup_update_timer=g_center_info_popup_update_timer+1
	if g_center_info_popup_update_timer<60 then return end
	g_center_info_popup_update_timer=0

	local center_matrix, center_success = server.getVehiclePos(center_flag.vehicle_id)
	if not center_success then return end
	local center_x, center_y, center_z = matrix.position(center_matrix)
	local radius = getFlagMapRadius('CENTER')
	local shrink_speed = getCenterFlagShrinkSpeed()
	local remaining_seconds = g_timer / 60

	for _, player_info in ipairs(server.getPlayers()) do
		local peer_id = player_info.id
		local player_matrix, player_success = server.getPlayerPos(peer_id)
		if player_success then
			local player_x, _, player_z = matrix.position(player_matrix)
			local dx = player_x - center_x
			local dz = player_z - center_z
			local center_distance = math.sqrt(dx * dx + dz * dz)
			local boundary_distance = radius - center_distance
			local time_text = '--'
			local is_warning = false
			if boundary_distance <= 0 then
				time_text = '00:00'
				is_warning = true
			elseif shrink_speed <= 0 then
				time_text = '--'
			else
				local seconds_to_boundary = boundary_distance / shrink_speed
				if seconds_to_boundary <= remaining_seconds then
					time_text = formatCenterBoundaryTime(seconds_to_boundary)
					is_warning = boundary_distance <= g_center_popup_warning_distance
				else
					time_text = 'Safe'
				end
			end

			local text = string.format('%.0fm/%.0fm\n%.0fm (%s)', center_distance, radius, boundary_distance, time_text)
			if is_warning then text = text .. '\nWarning' end
			local popup_id = g_center_popup_ids[peer_id]
			if not popup_id then
				popup_id = server.getMapID()
				g_center_popup_ids[peer_id] = popup_id
			end
			server.setPopup(peer_id, popup_id, text, true, text, center_x, center_y + 1000, center_z, 20000)
		else
			clearCenterInfoPopups(peer_id)
		end
	end
end

function clearBoundaryWarningPopups(peer_id)
	if peer_id then
		local popup_ids = g_boundary_warning_popup_ids[peer_id]
		if popup_ids then
			for _, popup_id in pairs(popup_ids) do server.removeMapID(peer_id, popup_id) end
		end
		g_boundary_warning_popup_ids[peer_id] = nil
		return
	end
	for pid, popup_ids in pairs(g_boundary_warning_popup_ids) do
		for _, popup_id in pairs(popup_ids) do server.removeMapID(pid, popup_id) end
	end
	g_boundary_warning_popup_ids = {}
end

function setBoundaryWarningPopup(peer_id, popup_key, is_show, x, y, z, distance)
	local popup_ids = g_boundary_warning_popup_ids[peer_id]
	if not popup_ids then
		if not is_show then return end
		popup_ids = {}
		g_boundary_warning_popup_ids[peer_id] = popup_ids
	end
	local popup_id = popup_ids[popup_key]
	if not popup_id then
		if not is_show then return end
		popup_id = server.getMapID()
		popup_ids[popup_key] = popup_id
	end
	local text = string.format('Warning\n%.0fm', distance or 0)
	server.setPopup(peer_id, popup_id, text, is_show, text, x, y + 10, z, 500)
end

-- Match sankou.lua's transform_to_attitude heading calculation exactly.
function getVehicleForwardDirection(vehicle_id)
	if not vehicle_id or vehicle_id < 0 then return nil end

	local vehicle_matrix, is_success = server.getVehiclePos(vehicle_id)
	if not is_success or not vehicle_matrix then return nil end

	local unlocked = math.abs(vehicle_matrix[10]) < 0.99999 -- m[3][2]
	local yaw = unlocked and math.atan(-vehicle_matrix[9], vehicle_matrix[11]) or 0 -- m[3][1], m[3][3]
	local heading = 360 - ((yaw / (math.pi * 2) + 1) % 1 * 360)
	local heading_rad = math.rad(heading)
	return {
		x = math.sin(heading_rad),
		z = math.cos(heading_rad),
	}
end

-- Show warnings while either boundary point is within the configured distance.
function updateBoundaryWarningPopups()
	if g_savedata.game_mode_sjac or not g_in_game or (g_savedata.battle_mode or 0) ~= 1 then
		clearBoundaryWarningPopups()
		return
	end

	local center_flag = g_savedata.flag_vehicles.CENTER
	if not center_flag then
		clearBoundaryWarningPopups()
		return
	end
	local center_matrix, center_success = server.getVehiclePos(center_flag.vehicle_id)
	if not center_success then return end
	local center_x, _, center_z = matrix.position(center_matrix)
	local radius = getFlagMapRadius('CENTER')

	for _, player_info in ipairs(server.getPlayers()) do
		local player = g_players[player_info.id]
		local peer_id = player_info.id
		if not player or not player.alive then
			clearBoundaryWarningPopups(peer_id)
		else
			local player_matrix, player_success = server.getPlayerPos(peer_id)
			if not player_success then
				clearBoundaryWarningPopups(peer_id)
			else
				local player_x, player_y, player_z = matrix.position(player_matrix)
				local dx = player_x - center_x
				local dz = player_z - center_z
				local distance = math.sqrt(dx * dx + dz * dz)
				if distance <= 0 then
					clearBoundaryWarningPopups(peer_id)
				else
					local nearest_x = center_x + dx / distance * radius
					local nearest_z = center_z + dz / distance * radius
					local nearest_distance = math.abs(distance - radius)
					setBoundaryWarningPopup(peer_id, 'nearest', nearest_distance <= g_center_popup_warning_distance, nearest_x, player_y, nearest_z, nearest_distance)

					local forward_direction = getVehicleForwardDirection(player.vehicle_id)
					local forward_x, forward_z, forward_distance = nil, nil, nil
					if forward_direction then
						local dot = dx * forward_direction.x + dz * forward_direction.z
						local discriminant = dot * dot - (distance * distance - radius * radius)
						if discriminant >= 0 then
							local root = math.sqrt(discriminant)
							local t1 = -dot - root
							local t2 = -dot + root
							local t = t1 > 0 and t1 or (t2 > 0 and t2 or nil)
							if t then
								forward_x = player_x + forward_direction.x * t
								forward_z = player_z + forward_direction.z * t
								forward_distance = t
							end
						end
					end
					setBoundaryWarningPopup(peer_id, 'forward', forward_distance and forward_distance <= g_center_popup_warning_distance, forward_x or player_x, player_y, forward_z or player_z, forward_distance)
				end
			end
		end
	end
end

-- Bombard the shortest circle-edge point and the forward-ray circle crossing
-- for a player or a Logout vehicle near or beyond the shrinking edge.
function bombardCenterBoundaryTarget(player, target_matrix, center_x, center_z, radius)
	local target_x, target_y, target_z = matrix.position(target_matrix)
	local dx = target_x - center_x
	local dz = target_z - center_z
	local distance = math.sqrt(dx * dx + dz * dz)
	local forward_direction = getVehicleForwardDirection(player.vehicle_id)

	if distance <= 0 then return end
	if distance > radius then
		if math.random(1, 40) == 1 and player.vehicle_id and player.vehicle_id >= 0 then
			local vehicle_matrix, vehicle_success = server.getVehiclePos(player.vehicle_id)
			if vehicle_success then server.spawnExplosion(vehicle_matrix, 0.2) end
		end
		return
	end

	local nearest_x = dx / distance
	local nearest_z = dz / distance
	local forward_x, forward_z, forward_distance = nil, nil, nil

	if forward_direction then
		local dot = dx * forward_direction.x + dz * forward_direction.z
		local discriminant = dot * dot - (distance * distance - radius * radius)
		if discriminant >= 0 then
			local root = math.sqrt(discriminant)
			local t1 = -dot - root
			local t2 = -dot + root
			local t = t1 > 0 and t1 or (t2 > 0 and t2 or nil)
			if t then
				forward_x = (dx + forward_direction.x * t) / radius
				forward_z = (dz + forward_direction.z * t) / radius
				forward_distance = t
			end
		end
	end

	local function spawnOutsideCircle(direction_x, direction_z)
		-- Keep every blast on one circular wall. Only the angle around that
		-- circumference varies, never the distance from the center.
		local base_angle = math.atan(direction_z, direction_x)
		local angle_offset = (math.random() - 0.5) * math.rad(12)
		local explosion_angle = base_angle + angle_offset
		local explosion_x = center_x + math.cos(explosion_angle) * radius
		local explosion_z = center_z + math.sin(explosion_angle) * radius
		server.spawnExplosion(matrix.translation(explosion_x, target_y, explosion_z), 0.2)
	end

	if radius - distance <= g_center_warning_distance and math.random(1, 40) == 1 then
		spawnOutsideCircle(nearest_x, nearest_z)
	end
	if forward_distance and forward_distance <= g_center_warning_distance and math.random(1, 40) == 1 then
		spawnOutsideCircle(forward_x, forward_z)
	end
end

function updateCenterBoundaryExplosions()
	if g_savedata.game_mode_sjac or not g_in_game or (g_savedata.battle_mode or 0) ~= 1 then return end

	local center_flag = g_savedata.flag_vehicles.CENTER
	if not center_flag then return end
	local center_matrix, center_success = server.getVehiclePos(center_flag.vehicle_id)
	if not center_success then return end
	local center_x, _, center_z = matrix.position(center_matrix)
	local radius = getFlagMapRadius('CENTER')

	-- 接続中はプレイヤー位置を基準に、登録車両へ爆発を発生させる。
	for _, player_info in ipairs(server.getPlayers()) do
		local player = g_players[player_info.id]
		if player and player.alive then
			local player_matrix, player_success = server.getPlayerPos(player_info.id)
			if player_success then
				bombardCenterBoundaryTarget(player, player_matrix, center_x, center_z, radius)
			end
		end
	end

	-- Logout 中はプレイヤー位置を取得できないため、登録車両位置を直接監視する。
	for _,player in pairs(g_players) do
		if player.logged_out and player.alive and player.vehicle_id and player.vehicle_id >= 0 then
			local vehicle_matrix, vehicle_success = server.getVehiclePos(player.vehicle_id)
			if vehicle_success then
				bombardCenterBoundaryTarget(player, vehicle_matrix, center_x, center_z, radius)
			end
		end
	end
end

function renewUiIds()
	clearCenterInfoPopups()
	clearBoundaryWarningPopups()
	for i,popup in ipairs(g_popups) do
		server.removeMapID(-1, popup.ui_id)
		popup.ui_id=server.getMapID()
		popup.is_dirty=true
	end

	for peer_id,supply in pairs(g_savedata.supply_vehicles) do
		local vehicle_matrix, is_success = server.getVehiclePos(supply.vehicle_id)
		if is_success then
			server.removeMapID(-1, supply.ui_id)
			supply.ui_id=server.getMapID()
			local x,y,z = matrix.position(vehicle_matrix)
			server.addMapLabel(-1, supply.ui_id, 1, 'supply', x, z)
		end
	end

	for name,flag in pairs(g_savedata.flag_vehicles) do
		local vehicle_matrix, is_success = server.getVehiclePos(flag.vehicle_id)
		if is_success then
			server.removeMapID(-1, flag.ui_id)
			flag.ui_id=server.getMapID()
			local x,y,z = matrix.position(vehicle_matrix)
			local r,g,b,a=getColor(name)
			local text = getFlagDisplayText(name)
			server.addMapObject(-1, flag.ui_id, 1, 9, x, z, 0, 0, flag.vehicle_id, 0, text, getFlagMapRadius(name), text, r, g, b, a)
		end
	end

	-- refresh vehicle per-player popups: remove old map ids and clear table so updateVehicle re-allocates
	for _, vehicle in ipairs(g_vehicles) do
		if vehicle.popup_ids then
			for pid, mid in pairs(vehicle.popup_ids) do
				server.removeMapID(-1, mid)
			end
			vehicle.popup_ids = {}
		elseif vehicle.popup_id then
			server.removeMapID(-1, vehicle.popup_id)
			vehicle.popup_id = nil
		end
	end

	g_player_status_dirty=true
end

function updatePlayerMapObject()
	local sv_players=server.getPlayers()
	local all_show = false
	if g_timer>0 then
		local sec=g_timer//60
		if(sec <= 300) then
			all_show = true
		end
	end

	for peer_id,player in pairs(g_players) do
		local popup=findPopup(player.popup_name)
		if popup then
			server.removeMapObject(-1, popup.ui_id)
		end

		if popup and g_savedata.show_friends and player.alive then
			local ui_id=popup.ui_id
			local r,g,b,a=getColor(player.team:lower())
			local vehicle=findVehicle(player.vehicle_id)
			local object_id=not vehicle and not player.logged_out and server.getPlayerCharacterID(peer_id) or nil
			for i,sv_player in ipairs(sv_players) do
				local other=g_players[sv_player.id]
				if not other or other.team==player.team or all_show then
					-- ログアウト中は自分用 peer_id がないため、全ての閲覧者に半透明で表示する。
					local a2=not player.logged_out and sv_player.id==peer_id and a or a//2
					if vehicle then
						server.addMapObject(sv_player.id, ui_id, 1, 2, 0, 0, 0, 0, vehicle.vehicle_id, -1, player.name, 0, vehicle.name, r, g, b, a2)
					elseif object_id then
						-- キャラクターアイコンは peer_id を使うため、ログアウト中には表示しない。
						server.addMapObject(sv_player.id, ui_id, 2, 1, 0, 0, 0, 0, -1, object_id, player.name, 0, player.name, r, g, b, a2)
					end
				end
			end
		end
	end
end

-- Support vehicle

function spawnSupply(peer_id)
	despawnSupply(peer_id)
	local vehicle_matrix=getAheadMatrix(peer_id, 1, 8)
	local vehicle_id=spawnAddonVehicle('supply', vehicle_matrix)
	if vehicle_id then
		local ui_id=server.getMapID()
		local x,y,z=matrix.position(vehicle_matrix)
		server.addMapLabel(-1, ui_id, 1, 'supply', x, z)
		g_savedata.supply_vehicles[peer_id]={
			vehicle_id=vehicle_id,
			ui_id=ui_id,
		}
	end
end

function despawnSupply(peer_id)
	local supply=g_savedata.supply_vehicles[peer_id]
	if supply then
		plannedDespawnVehicle(supply.vehicle_id)
		server.removeMapID(-1, supply.ui_id)
		g_savedata.supply_vehicles[peer_id]=nil
	end
end

function clearSupplies()
	for peer_id,supply in pairs(g_savedata.supply_vehicles) do
		if type(supply)=='table' then
			plannedDespawnVehicle(supply.vehicle_id)
			server.removeMapID(-1, supply.ui_id)
		else
			-- for backward compatibility
			plannedDespawnVehicle(supply)
		end
	end
	g_savedata.supply_vehicles={}
end

function isSupply(vehicle_id)
	for peer_id,supply in pairs(g_savedata.supply_vehicles) do
		if supply.vehicle_id==vehicle_id then
			return true
		end
	end
	return false
end

-- Return the base radius for CENTER: 1.5 times the midpoint-to-flag distance.
function getCenterFlagBaseRadius()
	local red = g_flag_assignments.RED
	local blue = g_flag_assignments.BLUE
	if not red or not blue then return g_flag_radius end

	local dx = (tonumber(red.x) or 0) - (tonumber(blue.x) or 0)
	local dz = (tonumber(red.z) or 0) - (tonumber(blue.z) or 0)
	return math.max(g_center_final_radius, math.sqrt(dx * dx + dz * dz) / 2 * 1.5)
end

function getCenterFlagShrinkSpeed()
	if g_savedata.game_mode_sjac or not g_in_game or g_battle_start_timer <= 0 then return 0 end
	return (getCenterFlagBaseRadius() - g_center_final_radius) / (g_battle_start_timer / 60)
end

-- Return the map radius for a flag. In SGAC battle mode, CENTER shrinks
-- linearly from its base radius to the configured final radius as the game timer counts down.
function getFlagMapRadius(name)
	name = string.upper(name or '')
	if g_debug_flag_radii[name] then
		return g_debug_flag_radii[name]
	end
	if name ~= 'CENTER' or (g_savedata.battle_mode or 0) ~= 1 then
		return g_flag_radius
	end

	local base_radius = getCenterFlagBaseRadius()
	if g_savedata.game_mode_sjac or not g_in_game or g_battle_start_timer <= 0 then
		return base_radius
	end

	local remaining_ratio = clamp(g_timer / g_battle_start_timer, 0, 1)
	return g_center_final_radius + (base_radius - g_center_final_radius) * remaining_ratio
end

function getFlagDisplayText(name)
	local upper_name = string.upper(name or '')
	if upper_name == 'CENTER' or string.sub(upper_name, 1, 13) == 'DEBUG_CENTER_' then
		local display_name = upper_name == 'CENTER' and 'BattleArea' or name
		return string.format('%s\nRadius: %.0fm', display_name, getFlagMapRadius(name))
	end
	return name
end

function refreshCenterFlagMapRadius()
	local flag = g_savedata.flag_vehicles.CENTER
	if not flag then return end

	local vehicle_matrix, is_success = server.getVehiclePos(flag.vehicle_id)
	if not is_success then return end
	local x, _, z = matrix.position(vehicle_matrix)
	local r, g, b, a = getColor('CENTER')
	local text = getFlagDisplayText('CENTER')
	--server.setVehicleTooltip(flag.vehicle_id, text)
	server.removeMapObject(-1, flag.ui_id)
	server.addMapObject(-1, flag.ui_id, 1, 9, x, z, 0, 0, flag.vehicle_id, 0, text, getFlagMapRadius('CENTER'), text, r, g, b, a)
end

function updateShrinkingCenterFlagRadius()
	if g_savedata.game_mode_sjac or not g_in_game or (g_savedata.battle_mode or 0) ~= 1 then return end
	if g_timer ~= 0 and g_timer % 60 ~= 0 then return end
	if g_center_radius_last_update == g_timer then return end
	g_center_radius_last_update = g_timer
	refreshCenterFlagMapRadius()
end

-- Spawn the altitude checker used to place a CENTER flag on the terrain.
-- Requires an addon vehicle tagged `name=alt` with an `alt` dial.
function spawnAltitudeChecker(x, z)
	local check_pos = matrix.translation(x, 10, z)
	local tile_data, tile_success = server.getTile(check_pos)
	if not (tile_success and tile_data and tile_data.name and tile_data.name ~= '') then
		return nil
	end
	return spawnAddonVehicle('alt', matrix.translation(x, g_altitude_scan_height, z))
end

function getGroundAltitudeFromChecker(check_vehicle_id, allow_negative)
	local data, is_success = server.getVehicleDial(check_vehicle_id, 'alt')
	if not (is_success and data and data.value and data.value > 0 and data.value < 4000) then
		return nil
	end
	local altitude = g_altitude_scan_height - data.value
	return allow_negative and altitude or math.max(0, altitude), data.value
end

function getFlagPlacementHeading(peer_id)
	if not peer_id or peer_id < 0 then return 0 end
	local x, _, z = server.getPlayerLookDirection(peer_id)
	if not x or not z or x*x+z*z < 0.000001 then return 0 end
	return math.deg(math.atan(x,z)) % 360
end

-- Only team flags own carriers; CENTER and debug markers keep their old path.
function requestTeamFlagPlacement(peer_id, name, x, z, fallback_y, ground_offset, flag_under_spawn)
	cancelPendingCenterFlagSpawns(name)
	if fallback_y==nil and ground_offset==nil then ground_offset=10 end
	local heading = getFlagPlacementHeading(peer_id)
	local tile, success = server.getTile(matrix.translation(x, 10, z))
	if success and tile and tile.name == '' then
		return spawnCarrierFlag(peer_id, name, x, z, heading)
	end
	local checker = spawnAltitudeChecker(x, z)
	if not checker then
		return spawnFlagAtDirect(peer_id, name, x, z, fallback_y or 0, flag_under_spawn)
	end
	table.insert(g_pending_center_flag_spawns, {
		peer_id=peer_id, name=name, x=x, z=z, fallback_y=fallback_y or 0,
		ground_offset=ground_offset, flag_under_spawn=flag_under_spawn,
		check_vehicle_id=checker, tries=0, team_placement=true, heading=heading,
	})
	return true
end

-- Queue a flag until its terrain altitude has been measured.
function cancelPendingCenterFlagSpawns(name)
	for i = #g_pending_center_flag_spawns, 1, -1 do
		local pending = g_pending_center_flag_spawns[i]
		if not name or pending.name == name then
			plannedDespawnVehicle(pending.check_vehicle_id)
			table.remove(g_pending_center_flag_spawns, i)
		end
	end
end

function spawnFlagAtAdjustedAltitude(peer_id, name, x, z, fallback_y, ground_offset)
	name = name:upper()
	if name == 'RED' or name == 'BLUE' then
		return requestTeamFlagPlacement(peer_id, name, x, z, fallback_y, ground_offset or 0)
	end
	cancelPendingCenterFlagSpawns(name)

	local check_vehicle_id = spawnAltitudeChecker(x, z)
	if not check_vehicle_id then
		spawnFlagAt(peer_id, name, x, z, fallback_y, false)
		return
	end

	table.insert(g_pending_center_flag_spawns, {
		peer_id = peer_id,
		name = name,
		x = x,
		z = z,
		fallback_y = fallback_y,
		ground_offset = ground_offset or 0,
		check_vehicle_id = check_vehicle_id,
		tries = 0,
	})
end

function updatePendingCenterFlagSpawns()
	for i = #g_pending_center_flag_spawns, 1, -1 do
		local pending = g_pending_center_flag_spawns[i]
		pending.tries = pending.tries + 1
		local ground_altitude = getGroundAltitudeFromChecker(pending.check_vehicle_id, pending.team_placement)
		if ground_altitude or pending.tries >= 600 then
			plannedDespawnVehicle(pending.check_vehicle_id)
			table.remove(g_pending_center_flag_spawns, i)
			if pending.team_placement and ground_altitude and ground_altitude < 0 then
				spawnCarrierFlag(pending.peer_id, pending.name, pending.x, pending.z, pending.heading)
			else
				local spawn_y = pending.fallback_y
				if ground_altitude and pending.ground_offset ~= nil then
					spawn_y = ground_altitude + pending.ground_offset
				end
				spawnFlagAtDirect(pending.peer_id, pending.name, pending.x, pending.z, spawn_y, pending.flag_under_spawn)
			end
			-- Spawning RED/BLUE can replace a pending CENTER entry. Resume the
			-- remaining checks next tick instead of iterating a mutated queue.
			return
		end
	end
end

function spawnCenterFlagAtAdjustedAltitude(peer_id, name, x, z, fallback_y)
	-- flag_center has a 27m pivot offset from its ground contact point.
	spawnFlagAtAdjustedAltitude(peer_id, name, x, z, fallback_y, 27)
end

-- Create or remove the CENTER flag according to the current battle mode.
function updateCenterFlag()
	if (g_savedata.battle_mode or 0) ~= 1 then
		cancelPendingCenterFlagSpawns('CENTER')
		despawnFlag(-1, 'CENTER')
		g_flag_assignments.CENTER = nil
		return
	end

	local red = g_flag_assignments.RED
	local blue = g_flag_assignments.BLUE
	if not red or not blue then return end

	local x = ((tonumber(red.x) or 0) + (tonumber(blue.x) or 0)) / 2
	local z = ((tonumber(red.z) or 0) + (tonumber(blue.z) or 0)) / 2
	local y = ((tonumber(red.y) or 0) + (tonumber(blue.y) or 0)) / 2
	local dx = (tonumber(red.x) or 0) - (tonumber(blue.x) or 0)
	local dz = (tonumber(red.z) or 0) - (tonumber(blue.z) or 0)
	local flag_distance = math.sqrt(dx * dx + dz * dz)
	local center_y = y

	if flag_distance >= g_center_altitude_check_distance_limit then
		cancelPendingCenterFlagSpawns('CENTER')
		center_y = 0
		spawnFlagAt(-1, 'CENTER', x, z, center_y, false, 'flag')
	else
		spawnCenterFlagAtAdjustedAltitude(-1, 'CENTER', x, z, y)
	end
	g_flag_assignments.CENTER = { idx = -1, name = 'CENTER', x = x, z = z, y = center_y }
end

function spawnFlag(peer_id, name)
	if name:upper() == 'RED' or name:upper() == 'BLUE' then
		local _, success = server.getPlayerPos(peer_id)
		if not success then announce('Failed to get player position.', peer_id); return false end
		local x,y,z = matrix.position(getAheadMatrix(peer_id, 9, 8))
		return requestTeamFlagPlacement(peer_id, name:upper(), x, z, y)
	end
	name = name:upper()
	despawnFlag(peer_id, name)
	local vehicle_matrix=getAheadMatrix(peer_id, 9, 8)
	local flag_name = 'flag'
	if name == 'RED' then
		flag_name = 'flag_red'
	elseif name == 'BLUE' then
		flag_name = 'flag_blue'
	end

	local vehicle_id=spawnAddonVehicle(flag_name, vehicle_matrix)

	if vehicle_id then
		local text = getFlagDisplayText(name)
		server.setVehicleTooltip(vehicle_id, text)
		local ui_id=server.getMapID()
		local x,y,z=matrix.position(vehicle_matrix)
		local r,g,b,a=getColor(name)
		server.addMapObject(-1, ui_id, 1, 9, x, z, 0, 0, vehicle_id, 0, text, getFlagMapRadius(name), text, r, g, b, a)
		g_savedata.flag_vehicles[name]={
			vehicle_id=vehicle_id,
			ui_id=ui_id,
		}
		if name == 'RED' then
			g_flag_assignments.RED = { idx = -1, name = name, x = tonumber(x), z = tonumber(z), y = y }
		elseif name == 'BLUE' then
			g_flag_assignments.BLUE = { idx = -1, name = name, x = tonumber(x), z = tonumber(z), y = y }
		end
		if name == 'RED' or name == 'BLUE' then
			updateCenterFlag()
			noteIffFlagPlaced(name)
		end
		markWebMapBattleAreaVisibleIfComplete()
		sendWebMapBattleArea(true)
	end
end

function spawnFlagAt(peer_id, name, x, z ,y, flag_under_spawn, flag_component_name)
	name = name:upper()
	if not x or not z then
		announce('Invalid coordinates for flag spawn.', peer_id)
		return false
	end
	if name == 'RED' or name == 'BLUE' then
		return requestTeamFlagPlacement(peer_id, name, x, z, y, nil, flag_under_spawn)
	end
	return spawnFlagAtDirect(peer_id, name, x, z, y, flag_under_spawn, flag_component_name)
end

function spawnFlagAtDirect(peer_id, name, x, z, y, flag_under_spawn, flag_component_name, carrier_matrix)
	name = name:upper()
	if not x or not z then
		announce('Invalid coordinates for flag spawn.', peer_id)
		return
	end
	-- remove existing flag with same name
	if not despawnFlag(peer_id, name, carrier_matrix ~= nil) then return false end
	--yが指定されていない場合は-100にする。これにより、地面に埋まる可能性があるが、少なくとも空中に浮かぶことはない。
	local altitude = 0
	if flag_under_spawn and y and y > 0 then
		altitude = -100
	else
		altitude = y or 0
	end
	local vehicle_matrix = carrier_matrix or matrix.translation(tonumber(x) or 0, altitude, tonumber(z) or 0)
	local flag_name = flag_component_name or 'flag'
	if not flag_component_name then
		if name == 'RED' or string.sub(name, 1, 4) == 'RED_' then
			flag_name = 'flag_red'
		elseif name == 'BLUE' or string.sub(name, 1, 5) == 'BLUE_' then
			flag_name = 'flag_blue'
		elseif name == 'CENTER' or string.sub(name, 1, 13) == 'DEBUG_CENTER_' then
			flag_name = 'flag_center'
		end
	end
	local vehicle_id
	if carrier_matrix then
		vehicle_id = spawnCarrierFlagVehicle(flag_name, vehicle_matrix)
	else
		vehicle_id = spawnAddonVehicle(flag_name, vehicle_matrix)
	end

	if vehicle_id then
		local text = getFlagDisplayText(name)
		server.setVehicleTooltip(vehicle_id, text)
		local ui_id = server.getMapID()
		local r, g, b, a = getColor(name)
		server.addMapObject(-1, ui_id, 1, 9, x, z, 0, 0, vehicle_id, 0, text, getFlagMapRadius(name), text, r, g, b, a)
		g_savedata.flag_vehicles[name] = {
			vehicle_id = vehicle_id,
			ui_id = ui_id,
			spawn_matrix = vehicle_matrix,
			on_carrier = carrier_matrix ~= nil,
		}
		if name == 'RED' then
			g_flag_assignments.RED = { idx = -1, name = name, x = tonumber(x), z = tonumber(z), y = y }
		elseif name == 'BLUE' then
			g_flag_assignments.BLUE = { idx = -1, name = name, x = tonumber(x), z = tonumber(z), y = y }
		end
		if name == 'RED' or name == 'BLUE' then
			updateCenterFlag()
			noteIffFlagPlaced(name)
		end
		markWebMapBattleAreaVisibleIfComplete()
		sendWebMapBattleArea(true)
		return vehicle_id
	else
		announce('Failed to spawn flag "' .. name .. '"', peer_id)
		return false
	end
end

function refreshFlagMapObjectAt(name, vehicle_matrix)
	local flag = g_savedata.flag_vehicles[name]
	if not flag then return end

	local x, _, z = matrix.position(vehicle_matrix)
	local text = getFlagDisplayText(name)
	local r, g, b, a = getColor(name)
	server.removeMapObject(-1, flag.ui_id)
	server.addMapObject(-1, flag.ui_id, 1, 9, x, z, 0, 0, flag.vehicle_id, 0, text, getFlagMapRadius(name), text, r, g, b, a)
end

-- Spawn a team marker the way the flag previously at this spot was spawned.
function respawnFlagAtPlacement(component_name, placed_flag, transform)
	if placed_flag.on_carrier then return spawnCarrierFlagVehicle(component_name, transform) end
	return (spawnAddonVehicle(component_name, transform))
end

function swapFlagPositions(peer_id)
	local red_flag = g_savedata.flag_vehicles.RED
	local blue_flag = g_savedata.flag_vehicles.BLUE
	if not red_flag or not blue_flag then
		announce('Both RED and BLUE flags are required.', peer_id)
		return false
	end

	local red_matrix, red_success = server.getVehiclePos(red_flag.vehicle_id)
	local blue_matrix, blue_success = server.getVehiclePos(blue_flag.vehicle_id)
	if not red_success or not blue_success then
		announce('Failed to get RED or BLUE flag position.', peer_id)
		return false
	end

	local red_x, red_y, red_z = matrix.position(red_matrix)
	local blue_x, blue_y, blue_z = matrix.position(blue_matrix)
	local red_assignment = g_flag_assignments.RED
	local blue_assignment = g_flag_assignments.BLUE

	local red_carrier=getAircraftCarrierState('RED')
	local blue_carrier=getAircraftCarrierState('BLUE')
	if #red_carrier.vehicle_ids>0 or #blue_carrier.vehicle_ids>0 then
		-- Static carrier sections stay in place. Replace the team markers and
		-- exchange ownership so later deletion removes the correct ship.
		-- getVehiclePos is not the spawn origin, so respawning from it would
		-- move the markers on every swap. Reuse the stored placements instead.
		red_matrix=red_flag.spawn_matrix or red_matrix
		blue_matrix=blue_flag.spawn_matrix or blue_matrix
		red_x,red_y,red_z=matrix.position(red_matrix)
		blue_x,blue_y,blue_z=matrix.position(blue_matrix)
		local new_red=respawnFlagAtPlacement('flag_red',blue_flag,blue_matrix)
		local new_blue=respawnFlagAtPlacement('flag_blue',red_flag,red_matrix)
		if not new_red or not new_blue then
			if new_red then plannedDespawnVehicle(new_red) end
			if new_blue then plannedDespawnVehicle(new_blue) end
			announce('Failed to replace carrier flags; positions unchanged.',peer_id)
			return false
		end
		plannedDespawnVehicle(red_flag.vehicle_id)
		plannedDespawnVehicle(blue_flag.vehicle_id)
		red_flag.vehicle_id=new_red
		blue_flag.vehicle_id=new_blue
		server.setVehicleTooltip(new_red,getFlagDisplayText('RED'))
		server.setVehicleTooltip(new_blue,getFlagDisplayText('BLUE'))
		local root=getAircraftCarrierState()
		root.flags.RED,root.flags.BLUE=blue_carrier,red_carrier
		g_aircraft_carrier_checks.RED,g_aircraft_carrier_checks.BLUE=g_aircraft_carrier_checks.BLUE,g_aircraft_carrier_checks.RED
		-- resetVehicleState briefly removes the ship, so repair here between matches,
		-- not at match start when vehicles are parked on the deck.
		repairAircraftCarrier(red_carrier)
		repairAircraftCarrier(blue_carrier)
		-- The team status shows each team's carrier HP, which has just changed owner.
		g_team_status_dirty=true
		g_player_status_dirty=true
	else
		local red_moved = server.setVehiclePos(red_flag.vehicle_id, blue_matrix)
		if not red_moved then
			announce('Failed to move RED flag.', peer_id)
			return false
		end
		local blue_moved = server.setVehiclePos(blue_flag.vehicle_id, red_matrix)
		if not blue_moved then
			local red_restored = server.setVehiclePos(red_flag.vehicle_id, red_matrix)
			local restore_status = red_restored and ' RED flag was restored.' or ' Failed to restore RED flag.'
			announce('Failed to move BLUE flag.'..restore_status, peer_id)
			return false
		end
	end
	red_flag.spawn_matrix,blue_flag.spawn_matrix=blue_flag.spawn_matrix,red_flag.spawn_matrix
	red_flag.on_carrier,blue_flag.on_carrier=blue_flag.on_carrier,red_flag.on_carrier
	cancelPendingCenterFlagSpawns()

	refreshFlagMapObjectAt('RED', blue_matrix)
	refreshFlagMapObjectAt('BLUE', red_matrix)

	g_flag_assignments.RED = {
		idx = blue_assignment and blue_assignment.idx or -1,
		name = 'RED',
		x = blue_x,
		z = blue_z,
		y = blue_assignment and blue_assignment.y or blue_y,
	}
	g_flag_assignments.BLUE = {
		idx = red_assignment and red_assignment.idx or -1,
		name = 'BLUE',
		x = red_x,
		z = red_z,
		y = red_assignment and red_assignment.y or red_y,
	}
	-- 1隻目は「最初に置いた位置」を指すので、位置と一緒にチームも入れ替える。
	if g_savedata.iff_first_team=='RED' then
		g_savedata.iff_first_team='BLUE'
	elseif g_savedata.iff_first_team=='BLUE' then
		g_savedata.iff_first_team='RED'
	end
	updateCenterFlag()
	sendWebMapBattleArea(true)

	announce('RED and BLUE flag positions swapped.', -1)
	return true
end

function despawnFlag(peer_id, name, keep_carrier)
	name=string.upper(name or '')
	cancelPendingCenterFlagSpawns(name)
	if not keep_carrier and (name=='RED' or name=='BLUE') then
		if not deleteAircraftCarrier(peer_id,true,name) then
			announce('Failed to remove '..name..' carrier. Retry ?mm delete_flag '..name..'.',peer_id)
			return false
		end
	end
	local flag=g_savedata.flag_vehicles[name]
	if flag then
		plannedDespawnVehicle(flag.vehicle_id)
		server.removeMapID(-1, flag.ui_id)
		g_savedata.flag_vehicles[name]=nil
	end
	if name=='RED' or name=='BLUE' then g_webmap_battle_area_visible=false end
	if not keep_carrier and (name=='RED' or name=='BLUE') then
		g_flag_assignments[name]=nil
		-- 旗の置き直し(despawn→spawn)は同じ tick で終わるので、IFF は次の tick にまとめて置き直す。
		g_iff_layout_dirty=true
	end
	sendWebMapBattleArea(true)
	return true
end

function clearFlags()
	cancelPendingCenterFlagSpawns()
	local names={RED=true,BLUE=true}
	for name,flag in pairs(g_savedata.flag_vehicles) do
		names[name]=true
	end
	for name in pairs(names) do
		despawnFlag(-1,name)
	end
	g_debug_flag_radii={}
	g_webmap_battle_area_visible=false
	sendWebMapBattleArea(true)
end

-- Utility Functions --

function announce(text, peer_id)
	server.announce('[Matchmaker]', text, peer_id)
end

-- 車両操作の成功通知など、通常運用では不要なログ。設定 debug_log が true のときだけ出す（失敗・拒否は announce で常に出す）。
function debugAnnounce(text, peer_id)
	if g_savedata.debug_log then announce(text, peer_id) end
end

function notify(title, text, type, peer_id)
	server.notify(-1, title, text, type)
	announce(title..'\n'..text, peer_id)
end

function getTableCount(table)
	local count=0
	for idx,p in pairs(table) do
		count=count+1
	end
	return count
end

function clamp(x,a,b)
	return x<a and a or x>b and b or x
end

function convert(value, type)
	local converter=g_converters[type]
	if converter then
		return converter(value)
	end
	return value
end

g_converters={
	integer=function(v)
		v=tonumber(v)
		return v and v//1|0
	end,
	number=function(v)
		return tonumber(v)
	end,
	boolean=function(v)
		if v=='true' then return true end
		if v=='false' then return false end
	end,
}

function getAheadMatrix(peer_id, y, z)
	local look_x, look_y, look_z=server.getPlayerLookDirection(peer_id)
	local position=server.getPlayerPos(peer_id)
	local offset=matrix.translation(0, y, -z)
	local rotation=matrix.rotationToFaceXZ(-look_x, -look_z)
	return matrix.multiply(position, matrix.multiply(rotation, offset))
end


-- CVN-78: playlist location "aircraft_carrier", component IDs 13/15/14.
-- The three XMLs use different local origins. Always place by these offsets,
-- rather than the approximate arrangement saved in the mission editor.
g_aircraft_carrier_parts={
	{component_id=13, z=-112.25, name='stern', spawn_offset={x=.625,y=-.125,z=.375}},
	{component_id=15, z=-3.75, name='mid', spawn_offset={x=2,y=-.125,z=0}},
	{component_id=14, z=108.5, name='bow', spawn_offset={x=2,y=-.125,z=-.375}},
}
g_aircraft_carrier_default_y=20
-- Starboard, aft of the island. Keep the landing lane clear.
g_aircraft_carrier_flag_offset={x=30, y=0.252, z=-120}
-- ?mm tp: inside the bridge by the forward windows (floor 21.875 m, 0.5 m above it), facing the bow.
g_aircraft_carrier_tp_offset={x=18.5, y=22.4, z=-78.5}
g_aircraft_carrier_checks={}
g_aircraft_carrier_loaded={}

-- 空母 HP: 登録車両と同じくアドオン側で管理する。被弾は試合中だけ数え、
-- 試合開始時と出現時に g_savedata.carrier_hp へ戻す。0 で撃沈扱い（CIWS 停止）。
function findAircraftCarrierOwner(vehicle_id)
	for label,state in pairs(getAircraftCarrierStates()) do
		for _,id in ipairs(state.vehicle_ids) do
			if id==vehicle_id then return label,state end
		end
	end
end

-- 通常は HP が減った空母だけを修復する。試合終了時は全区画を修復する。
-- リセット後の keypad を信用せず、次の tick で全基へ書き直す。
function repairAircraftCarrier(state,force)
	if type(server.resetVehicleState)~='function' then return end
	if not force and (not state.hp or state.hp>=state.max_hp) then return end
	for _,id in ipairs(state.vehicle_ids) do
		server.resetVehicleState(id)
		server.setVehicleInvulnerable(id,false)
	end
	resetAircraftCarrierHp(state)
	local anchor=state.ciws_components and state.ciws_components['13']
	local runtime=anchor and g_carrier_ciws_runtime[anchor]
	if runtime then runtime.mounts={} end
end

function resetAircraftCarrierHp(state)
	state.max_hp=math.max((g_savedata.carrier_hp or 30000)//1|0,1)
	state.hp=state.max_hp
	state.damage_in_frame=0
	state.damage_carry=0
	-- 撃沈で止めた CIWS は、次の試合、修復、再出現で戻す。
	if state.destroyed then state.destroyed=nil;state.ciws_enabled=state.ciws_resume;state.ciws_assignments={} end
	g_team_status_dirty=true
	g_player_status_dirty=true
end

-- A missile on a CIWS (many small parts) fires ~10x the damage events of one on the
-- 1-block hull (measured), so CIWS damage counts at this rate.
g_carrier_ciws_damage_scale=0.1
-- Carrier HP and damage are both in this larger unit (HP 60000 = 1000 raw damage);
-- the per-tick cap max_damage applies to raw damage, so it is scaled too.
g_carrier_damage_multiplier=60
-- Damage popup over the hit section, like registered vehicles (shows multiplied damage).
g_carrier_damage_popups={}
g_carrier_damage_popup_height=20

-- Missiles that hit the carrier are removed on the next tick. The API does not say what
-- caused damage, and the reported voxel is the damaged component's origin: a hull panel
-- reports its corner, up to ~28 m from where it was hit. So candidates are tracked
-- contacts (missiles are vehicles) within a wide radius of that voxel: not the carrier,
-- not a registered vehicle, not a flag, and without seats. The carrier is static, so a
-- missile stuck in it does not move; one in flight (a salvo, a near miss) does. A
-- candidate is removed once it moved less than g_carrier_missile_still in one tick,
-- watched while it moves, and dropped when it leaves the radius.
g_carrier_missile_cleanup_radius=40
g_carrier_missile_still=0.5   -- m per tick
g_carrier_missile_watch_ticks=300
g_carrier_hit_points={}       -- [carrier vehicle_id]={x,y,z,amount}: largest event this tick
g_carrier_missile_despawns={} -- [vehicle_id]={x,y,z,hx,hy,hz,ticks}: last position, hit point, ticks watched

-- Flags stand on the carrier and have no seats. Their moving bodies share the group.
local function carrierFlagGroups()
	local groups={}
	for _,flag in pairs(g_savedata.flag_vehicles or {}) do
		local contact=flag.vehicle_id and g_ciws_contacts[flag.vehicle_id]
		if contact and contact.group_id then groups[contact.group_id]=true end
	end
	return groups
end

local function isCarrierFlagVehicle(id,flag_groups)
	for _,flag in pairs(g_savedata.flag_vehicles or {}) do
		if flag.vehicle_id==id then return true end
	end
	local contact=g_ciws_contacts[id]
	return contact and contact.group_id and flag_groups[contact.group_id] or false
end

local function vehicleHasSeats(id)
	local data,has_data=server.getVehicleComponents(id)
	local seats=has_data and data and data.components and data.components.seats
	return type(seats)=='table' and next(seats)~=nil
end

-- An aircraft's moving parts (folding wings, gear) are separate seatless vehicles in its
-- group, and only the seated body is registered. Its missiles are in the same group too
-- (they spawn with it), so the group alone cannot tell them apart: a seatless vehicle is
-- kept while it is within g_carrier_missile_parent_keep of a seated or registered vehicle
-- of its group. A fired missile is away from its launcher.
g_carrier_missile_parent_keep=50
local function carrierGroupAnchors(group_id,cache)
	local anchors=cache[group_id]
	if anchors then return anchors end
	anchors={}
	for id,contact in pairs(g_ciws_contacts) do
		if contact.group_id==group_id and (findVehicle(id) or vehicleHasSeats(id)) then
			local position,found=server.getVehiclePos(id)
			if found and position then
				local x,y,z=matrix.position(position)
				table.insert(anchors,{x=x,y=y,z=z})
			end
		end
	end
	cache[group_id]=anchors
	return anchors
end

local function isNearGroupAnchor(group_id,x,y,z,cache)
	if not group_id then return false end
	local keep2=g_carrier_missile_parent_keep^2
	for _,a in ipairs(carrierGroupAnchors(group_id,cache)) do
		if (x-a.x)^2+(y-a.y)^2+(z-a.z)^2<=keep2 then return true end
	end
	return false
end

function updateCarrierMissileCleanup()
	local queued=g_carrier_missile_despawns
	g_carrier_missile_despawns={}
	local radius=g_carrier_missile_cleanup_radius
	for id,candidate in pairs(queued) do
		local position,found=server.getVehiclePos(id)
		if found and position then
			local x,y,z=matrix.position(position)
			local moved=math.sqrt((x-candidate.x)^2+(y-candidate.y)^2+(z-candidate.z)^2)
			local distance=math.sqrt((x-candidate.hx)^2+(y-candidate.hy)^2+(z-candidate.hz)^2)
			if distance>radius then
				-- left the radius: a near miss, kept
			elseif moved<g_carrier_missile_still then
				plannedDespawnVehicle(id)
			elseif candidate.ticks<g_carrier_missile_watch_ticks then
				candidate.x,candidate.y,candidate.z,candidate.ticks=x,y,z,candidate.ticks+1
				g_carrier_missile_despawns[id]=candidate
			end
		end
	end
	local hits=g_carrier_hit_points
	if next(hits)==nil then return end
	g_carrier_hit_points={}
	local radius2=radius^2
	local flag_groups=carrierFlagGroups()
	local anchors={} -- [group_id]={positions}, built on first need
	for carrier_id,hit in pairs(hits) do
		local transform,ok=server.getVehiclePos(carrier_id,hit.x,hit.y,hit.z)
		if ok and transform then
			local hx,hy,hz=matrix.position(transform)
			for id,contact in pairs(g_ciws_contacts) do
				if not g_carrier_missile_despawns[id] and not isAircraftCarrierVehicle(id) and not findVehicle(id)
					and not isCarrierFlagVehicle(id,flag_groups) and not isIffSenderVehicle(id) then
					local position,found=server.getVehiclePos(id)
					if found and position then
						local x,y,z=matrix.position(position)
						if (x-hx)^2+(y-hy)^2+(z-hz)^2<=radius2 and not vehicleHasSeats(id)
							and not isNearGroupAnchor(contact.group_id,x,y,z,anchors) then
							g_carrier_missile_despawns[id]={x=x,y=y,z=z,hx=hx,hy=hy,hz=hz,ticks=0}
						end
					end
				end
			end
		end
	end
end

function addAircraftCarrierDamage(vehicle_id,damage_amount,voxel_x,voxel_y,voxel_z)
	local _,state=findAircraftCarrierOwner(vehicle_id)
	if not state then return false end
	local hit=g_carrier_hit_points[vehicle_id]
	if not hit or damage_amount>hit.amount then
		g_carrier_hit_points[vehicle_id]={x=voxel_x or 0,y=voxel_y or 0,z=voxel_z or 0,amount=damage_amount}
	end
	if g_in_game then
		local kind=classifyCarrierDamage(state.sections and state.sections[vehicle_id],voxel_x or 0,voxel_y or 0,voxel_z or 0)
		if kind=='ciws_base' or kind=='ciws_turret' then damage_amount=damage_amount*g_carrier_ciws_damage_scale end
		state.damage_in_frame=(state.damage_in_frame or 0)+damage_amount*g_carrier_damage_multiplier
		state.damage_vehicle_id=vehicle_id
	end
	return true
end

function removeAircraftCarrierPopup(label)
	local popup=g_carrier_damage_popups[label]
	if not popup then return end
	for peer_id,map_id in pairs(popup.ids) do server.removeMapID(peer_id,map_id) end
	g_carrier_damage_popups[label]=nil
end

-- Same timing as a registered vehicle's popup for other teams: values add up while shown.
function updateAircraftCarrierPopup(label,state,applied)
	local popup=g_carrier_damage_popups[label]
	if applied>0 and g_savedata.damage_popup then
		if not popup then popup={value=0,time=0,ids={}};g_carrier_damage_popups[label]=popup end
		if popup.time<=0 then popup.value=0 end
		popup.value=popup.value+applied
		popup.time=120
		popup.vehicle_id=state.damage_vehicle_id or state.vehicle_ids[1]
	end
	if not popup or popup.time<=0 then return end
	popup.time=popup.time-1
	local is_show=popup.time>0 and popup.value>=(g_savedata.min_damage_popup or 0)
	local hp_percent=state.hp and state.max_hp and math.floor(state.hp/state.max_hp*100) or 0
	local text=tostring(popup.value//1|0)..'|'..hp_percent..'%'
	for _,player in ipairs(server.getPlayers()) do
		local map_id=popup.ids[player.id]
		if not map_id then map_id=server.getMapID();popup.ids[player.id]=map_id end
		server.setPopup(player.id,map_id,text,is_show,text,0,g_carrier_damage_popup_height,0,g_savedata.damage_popup_distance,popup.vehicle_id)
	end
end

-- Where on the carrier a damage event is (CIWS damage is scaled down).
-- Voxel coordinates are assumed to be the section's editor grid (0.25 m, section origin).
function classifyCarrierDamage(section,x,y,z)
	if not section then return 'unknown' end
	local cx,cy,cz=x/4,y/4,z/4+section.z
	if section.component_id==15 and math.abs(x)>=83 and math.abs(y+40)<=2 then return 'radar' end
	for _,m in ipairs(g_carrier_ciws_mounts or {}) do
		if m.component_id==section.component_id and (cx-m.x)^2+(cz-m.z)^2<=9 and cy>=-5 then
			return section.main and 'ciws_base' or 'ciws_turret'
		end
	end
	return section.main and 'hull' or 'moving_other'
end

function updateAircraftCarrierHp()
	for label,state in pairs(getAircraftCarrierStates()) do
		if #state.vehicle_ids>0 and not state.hp then resetAircraftCarrierHp(state) end
		-- Scaled CIWS damage is fractional: apply whole points, carry the rest.
		local damage=(state.damage_in_frame or 0)+(state.damage_carry or 0)
		state.damage_in_frame=0
		state.damage_carry=damage-damage//1
		damage=damage//1
		local applied=0
		if damage>0 then
			if state.hp and state.hp>0 then
				applied=math.min(damage,(g_savedata.max_damage or damage)*g_carrier_damage_multiplier,state.hp)
				state.hp=math.max(state.hp-applied,0)//1|0
				g_team_status_dirty=true
				g_player_status_dirty=true
				if state.hp==0 then
					state.ciws_resume=state.ciws_enabled
					ciwsStopCarrier(state)
					state.destroyed=true
					announce('CVN-78 '..label..' destroyed.',-1)
					g_finish_dirty=true
				end
			end
		end
		updateAircraftCarrierPopup(label,state,applied)
	end
end

-- 試合中に HP が 0 になったチームの空母。checkFinish でそのチームを敗北にする。
function isAircraftCarrierDestroyed(team)
	local root=g_savedata.aircraft_carrier
	local state=team and root and root.flags and root.flags[team]
	return state and state.destroyed and true or false
end

-- 左上のチーム表示に、そのチームの空母 HP を 1 行加える。
function aircraftCarrierHpText(team)
	local root=g_savedata.aircraft_carrier
	local state=team and root and root.flags and root.flags[team]
	if not state or #state.vehicle_ids==0 or not state.hp then return nil end
	return 'Carrier HP:'..math.max(state.hp//1|0,0)
end

function teamStatusTitle(team_name)
	local hp_text=aircraftCarrierHpText(team_name)
	return hp_text and trim(team_name)..'\n'..hp_text or trim(team_name)
end

function getAircraftCarrierState(owner)
	if not g_savedata.aircraft_carrier then
		g_savedata.aircraft_carrier={vehicle_ids={}, transforms={}}
	end
	local root=g_savedata.aircraft_carrier
	root.flags=root.flags or {}
	if not owner then return root end
	if not root.flags[owner] then root.flags[owner]={vehicle_ids={}, transforms={}} end
	return root.flags[owner]
end

function getAircraftCarrierStates()
	return {MANUAL=getAircraftCarrierState(), RED=getAircraftCarrierState('RED'), BLUE=getAircraftCarrierState('BLUE')}
end

-- g_savedata.aircraft_carrier exists once any carrier helper has run; check the sections.
function hasAircraftCarrier()
	for _,state in pairs(getAircraftCarrierStates()) do
		if #state.vehicle_ids>0 then return true end
	end
	return false
end

-- spawnAddonComponent applies the playlist offset; compensate to place the
-- flag's physical root just above the deck, rather than burying its base.
function spawnCarrierFlagVehicle(name, transform)
	local addon_index,success=server.getAddonIndex()
	if not success then return nil end
	local addon=server.getAddonData(addon_index)
	if not addon then return nil end
	for location_index=0,addon.location_count-1 do
		local location=server.getLocationData(addon_index,location_index)
		for component_index=0,location.component_count-1 do
			local component=server.getLocationComponentData(addon_index,location_index,component_index)
			if component and component.type=='vehicle' then
				for _,tag in pairs(component.tags or {}) do
					if tag=='name='..name then
						local spawn_transform=matrix.multiply(transform,matrix.translation(0,9.75,-1.125))
						local spawned,ok=server.spawnAddonComponent(spawn_transform,addon_index,location_index,component_index)
						if ok and spawned and spawned.vehicle_ids then return spawned.vehicle_ids[1] end
						return nil
					end
				end
			end
		end
	end
end

function spawnCarrierFlag(peer_id, name, x, z, heading)
	if not despawnFlag(peer_id,name) then return false end
	local base=spawnAircraftCarrier(peer_id,x,z,heading,g_aircraft_carrier_default_y,name)
	if not base then return false end
	local offset=g_aircraft_carrier_flag_offset
	local transform=matrix.multiply(base,matrix.translation(offset.x,offset.y,offset.z))
	local fx,fy,fz=matrix.position(transform)
	local flag=spawnFlagAtDirect(peer_id,name,fx,fz,fy,false,nil,transform)
	if not flag then
		deleteAircraftCarrier(peer_id,true,name)
		return false
	end
	return flag
end

function isAircraftCarrierVehicle(vehicle_id)
	for _,state in pairs(getAircraftCarrierStates()) do
		for _,id in ipairs(state.vehicle_ids) do
			if id==vehicle_id then return true end
		end
	end
	return false
end

function forgetAircraftCarrierVehicle(vehicle_id)
	for _,state in pairs(getAircraftCarrierStates()) do
		for i=#state.vehicle_ids,1,-1 do
			if state.vehicle_ids[i]==vehicle_id then table.remove(state.vehicle_ids,i) end
		end
		state.transforms[vehicle_id]=nil
	end
	g_aircraft_carrier_loaded[vehicle_id]=nil
end

function alignAircraftCarrierVehicle(vehicle_id)
	-- Static addon vehicles are placed by the spawn call. Do not teleport them
	-- from onVehicleLoad; this callback only excludes them from combat linking.
	g_pending_link_requests[vehicle_id]=nil
	g_aircraft_carrier_loaded[vehicle_id]=true
	-- 空母は被弾させ、アドオン側の空母 HP で耐久を管理する。
	if type(server.setVehicleInvulnerable)=='function' then server.setVehicleInvulnerable(vehicle_id,false) end
end

function updateAircraftCarrierSpawnCheck()
	for owner,check in pairs(g_aircraft_carrier_checks) do
		-- Fixed delays from spawn do not guarantee the vehicle has loaded.
		local loaded=true
		for _,vehicle_id in ipairs(getAircraftCarrierState(owner~='MANUAL' and owner or nil).vehicle_ids) do
			if not g_aircraft_carrier_loaded[vehicle_id] then loaded=false; break end
		end
		if loaded then
			check.ticks=check.ticks-1
			if check.ticks==0 then
				g_aircraft_carrier_checks[owner]=nil
				announce('CVN-78 '..owner..' loaded.',check.peer_id)
			end
		end
	end
end

function getAircraftCarrierAddonIndex()
	local addon_index,is_success=server.getAddonIndex()
	if not is_success then return nil,'Current addon not found.' end
	local addon_data=server.getAddonData(addon_index)
	if not addon_data then return nil,'Current addon data not found.' end
	for location_index=0,addon_data.location_count-1 do
		local location=server.getLocationData(addon_index,location_index)
		if location and location.name=='aircraft_carrier' then
			local found={}
			for component_index=0,location.component_count-1 do
				local component=server.getLocationComponentData(addon_index,location_index,component_index)
				if component and component.type=='vehicle' then found[component.id]=component_index end
			end
			for _,part in ipairs(g_aircraft_carrier_parts) do
				if not found[part.component_id] then
					return nil,'Carrier component missing: '..part.name..' (ID '..part.component_id..').'
				end
			end
			return addon_index,nil,location_index,found
		end
	end
	return nil,'Playlist location "aircraft_carrier" not found.'
end

function deleteAircraftCarrier(peer_id, silent, owner)
	g_aircraft_carrier_checks[owner or 'MANUAL']=nil
	removeAircraftCarrierPopup(owner or 'MANUAL')
	local state=getAircraftCarrierState(owner)
	ciwsStopCarrier(state)
	local ids=state.vehicle_ids
	state.vehicle_ids={}
	local removed=0
	for _,vehicle_id in ipairs(ids) do
		local deleted=plannedDespawnVehicle(vehicle_id)
		local _,exists=server.getVehicleData(vehicle_id)
		if deleted or not exists then
			state.transforms[vehicle_id]=nil
			g_aircraft_carrier_loaded[vehicle_id]=nil
			g_pending_link_requests[vehicle_id]=nil
			removed=removed+1
		else
			table.insert(state.vehicle_ids,vehicle_id)
		end
	end
	local remaining=#state.vehicle_ids
	if not silent then
		if remaining>0 then
			announce('Carrier removal incomplete: '..remaining..' section(s) remain. Retry ?mm delete_carrier.',peer_id)
		elseif #ids==0 then
			announce('No command-spawned carrier to remove.',peer_id)
		else
			announce('Carrier removed ('..removed..' sections).',peer_id)
		end
	end
	if remaining==0 then state.hp,state.max_hp,state.damage_in_frame,state.damage_carry,state.destroyed,state.sections=nil,nil,nil,nil,nil,nil end
	g_team_status_dirty=true
	g_player_status_dirty=true
	sendWebMapBattleArea(true)
	return remaining==0
end

function spawnAircraftCarrier(peer_id, x, z, heading, y, owner)
	for _,value in pairs({x=x,z=z,heading=heading,y=y}) do
		if type(value)~='number' or value~=value or math.abs(value)==math.huge then
			announce('Carrier coordinates, heading and height must be finite numbers.',peer_id)
			return
		end
	end
	if (x==nil)~=(z==nil) then
		announce('Specify both x and z: ?mm carrier [x z [heading [y]]]',peer_id)
		return
	end
	local state=getAircraftCarrierState(owner)
	if #state.vehicle_ids>0 then
		announce('A carrier is already tracked. Use ?mm delete_carrier first.',peer_id)
		return
	end
	local addon_index,reason,location_index,component_indices=getAircraftCarrierAddonIndex()
	if addon_index==nil then announce(reason,peer_id);return end
	if x==nil then
		if peer_id<0 then
			announce('Server console requires coordinates: ?mm carrier x z [heading [y]]',peer_id)
			return
		end
		local player_transform,is_success=server.getPlayerPos(peer_id)
		if not is_success then announce('Failed to get player position.',peer_id);return end
		local look_x,_,look_z=server.getPlayerLookDirection(peer_id)
		if heading==nil then
			if look_x and look_z and look_x*look_x+look_z*look_z>0.000001 then
				heading=math.deg(math.atan(look_x,look_z))
			else heading=0 end
		end
		local px,_,pz=matrix.position(player_transform)
		x=px+math.sin(math.rad(heading))*300
		z=pz+math.cos(math.rad(heading))*300
	end
	heading=(heading or 0)%360
	y=y or g_aircraft_carrier_default_y -- Deck at y + 0.127 m.
	local base=matrix.multiply(matrix.translation(x,y,z),matrix.rotationY(math.rad(heading)))
	state.ciws_components={}
	state.sections={}
	state.ciws_team=owner or (g_players[peer_id] and g_players[peer_id].team)
	for _,part in ipairs(g_aircraft_carrier_parts) do
		local transform=matrix.multiply(base,matrix.translation(0,0,part.z))
		local offset=part.spawn_offset
		-- The engine adds playlist spawn_local_offset in vehicle-local axes.
		-- Cancel it before spawning; keep transform as the intended origin.
		local spawn_transform=matrix.multiply(transform,matrix.translation(-offset.x,-offset.y,-offset.z))
		-- Follow the bundled game's current addon spawning code: component index
		-- selects the prefab; vehicle_ids contains actual vehicle IDs, not group IDs.
		local component,is_success=server.spawnAddonComponent(spawn_transform,addon_index,location_index,component_indices[part.component_id])
		local vehicle_ids=component and component.vehicle_ids
		if is_success and component and component.type=='vehicle' and type(vehicle_ids)=='table' and #vehicle_ids>0 then
			state.ciws_components[tostring(part.component_id)]=vehicle_ids[1]
			-- Section and body of each vehicle ID, for classifyCarrierDamage. [1] is the hull body.
			for index,vehicle_id in ipairs(vehicle_ids) do state.sections[vehicle_id]={name=part.name,z=part.z,component_id=part.component_id,main=index==1} end
			for _,vehicle_id in ipairs(vehicle_ids) do
				table.insert(state.vehicle_ids,vehicle_id)
				state.transforms[vehicle_id]=transform
				g_pending_link_requests[vehicle_id]=nil
			end
		else
			local cleaned=deleteAircraftCarrier(peer_id,true,owner)
			local cleanup_command=owner and ('?mm delete_flag '..owner) or '?mm delete_carrier'
			announce('Carrier spawn failed: '..part.name..'. '..(cleaned and 'Partial spawn removed.' or 'Cleanup incomplete; use '..cleanup_command..'.'),peer_id)
			return
		end
	end
	sendWebMapBattleArea(true)
	state.ciws_enabled=true
	state.ciws_assignments={}
	state.destroyed=nil
	resetAircraftCarrierHp(state)
	g_aircraft_carrier_checks[owner or 'MANUAL']={ticks=2,peer_id=peer_id}
	local cleanup_command=owner and ('?mm delete_flag '..owner) or '?mm delete_carrier'
	announce(string.format('CVN-78 %s spawn requested (3 sections): x=%.2f z=%.2f heading=%.1f y=%.2f. Ready after all onVehicleLoad; cleanup: %s',owner or 'MANUAL',x,z,heading,y,cleanup_command),peer_id)
	return base
end


function spawnAddonVehicle(name, transform_matrix)
	local addon_index, is_success = server.getAddonIndex()
	if not is_success then return end

	local search_tag='name='..name
	local addon_data=server.getAddonData(addon_index)
	for location_index=0,addon_data.location_count-1 do
		local location_data=server.getLocationData(addon_index, location_index)
		for component_index=0,location_data.component_count-1 do
			local component_data= server.getLocationComponentData(addon_index, location_index, component_index)
			if component_data.type=='vehicle' then
				for _,tag_pair in pairs(component_data.tags) do
					if tag_pair==search_tag then
						return server.spawnAddonVehicle(transform_matrix, addon_index, component_data.id)
					end
				end
			end
		end
	end
end

function findEmptySlot(object_id, slot)
	local equipment_id=server.getCharacterItem(object_id, slot)
	if equipment_id==0 then
		return slot
	end
	if slot>=2 and slot<9 then
		return findEmptySlot(object_id, slot+1)
	end
end

function getColor(name)
	local color_name = string.lower(name or '')
	if color_name == 'red' or string.sub(color_name, 1, 4) == 'red_' then
		return table.unpack(g_colors.red)
	elseif color_name == 'blue' or string.sub(color_name, 1, 5) == 'blue_' then
		return table.unpack(g_colors.blue)
	end
	return table.unpack(g_colors[color_name] or g_color_default)
end

g_colors={
	red		={255,0  ,0,  255},
	green	={0,  255,0,  255},
	blue	={0,  0,  255,255},
	yellow	={255,255,0,  255},
	ylw		={255,255,0,  255},
	pink	={255,0,  255,255},
	cyan	={0,  255,255,255},
	white	={225,225,225,255},
	black	={30, 30, 30, 255},
}
g_color_default={255,127,39,255}

function validateArgs(command_define, args, peer_id)
	if command_define.args then
		for i,arg_define in ipairs(command_define.args) do
			if #args < i then
				if arg_define.require then
					announce('Argument not enough. Except ['..arg_define.name..'].', peer_id)
					return false
				end
				break
			end
			local value, is_success=validateArg(arg_define, args[i])
			if not is_success then return false end
			args[i]=value
		end
	end
	return true
end

function validateArg(arg_define, arg, peer_id)
	local value=convert(arg, arg_define.type)
	if value==nil then
		announce('Except '..arg_define.type..' to ['..arg_define.name..'].', peer_id)
		return nil, false
	end
	if arg_define.type=='integer' or arg_define.type=='number' then
		if arg_define.min and value<arg_define.min then
			announce(arg_define.name ..'cannot be set to less than '..tostring(arg_define.min), peer_id)
			return nil, false
		end
		if arg_define.max and value>arg_define.max then
			announce(arg_define.name ..'cannot be set to greater than '..tostring(arg_define.max), peer_id)
			return nil, false
		end
	end
	return value, true
end

----

function trim(str, max_width_option)
	local max_width = max_width_option or 1000
	local w=0
	for i=1,#str do
		w=w+getWidth(str:byte(i))
		if w>max_width then
			return str:sub(1,i-1)
		end
	end
	return str
end
-- 文字列の表示幅（getWidth の合計）。
function getTextWidth(str)
	local w=0
	for i=1,#str do w=w+getWidth(str:byte(i)) end
	return w
end

-- 表示幅が target_width に最も近くなるよう、末尾に空白を足す。
function padTextToWidth(str,target_width)
	local space_width=getWidth(string.byte(' '))
	local count=math.max(0,math.floor((target_width-getTextWidth(str))/space_width+0.5))
	return str..string.rep(' ',count)
end

function getWidth(char_byte)
	local idx=char_byte-31
	return idx>0 and idx<=#cwl and cwl[idx] or cwl[1]
end

cwl={
	41,40,60,95,85,123,108,34,45,45,81,85,40,48,40,55,85,85,85,85,85,85,85,85,85,85,40,40,85,85,
	85,64,133,94,94,93,108,82,77,108,109,50,41,92,78,134,112,115,89,115,92,81,82,108,89,137,
	87,84,85,49,55,49,85,66,86,83,91,71,91,83,51,91,91,38,38,79,38,138,91,89,91,91,61,71,54,91,
	75,116,78,75,70,56,81,56,85
}

-- ============================================================
--  座標エンコード / デコード (encode_position 方式)
--  x, h, y: -128000 ~ 128000 → 0 ~ 256000 (各18bit)
--  float1 (30bit): x(18bit)      | y_upper12(12bit)
--  float2 (30bit): y_lower6(6bit) | h(18bit) | name_token(6bit)
-- ============================================================
local function _enc30(n)
	local b=n & 0xFFFFFF
	local hi6=(n>>24) & 63
	local q=((hi6>>5)&1)<<7 | (hi6&31)
	return ('f'):unpack(('I3B'):pack(b, q+66))
end

local function _dec30(x)
	local b,a=('I3B'):unpack(('f'):pack(x))
	if not((66<=a and a<=126) or (194<=a and a<=254)) then return false,0 end
	local n=(a-66>>2&32 | a-66&31)<<24 | b
	return true,n
end

function encodeCoords(x,h,y,name_token)
	name_token=name_token or 0
	local xe=math.max(0,math.min(256000, (x//1|0)+128000))
	local he=math.max(0,math.min(256000, (h//1|0)+128000))
	local ye=math.max(0,math.min(256000, (y//1|0)+128000))
	local n1=(ye>>6)<<18 | xe
	local n2=(ye & 63)<<24 | he<<6 | (name_token & 63)
	return _enc30(n1),_enc30(n2)
end

function decodeCoords(f1,f2)
	local ok1,n1=_dec30(f1)
	local ok2,n2=_dec30(f2)
	if not ok1 or not ok2 then return false,0,0,0,0 end
	local xe=n1 & 262143
	local yhi=(n1>>18) & 4095
	local name_token=n2 & 63
	local he=(n2>>6) & 262143
	local ye=yhi<<6 | (n2>>24) & 63
	return true, xe-128000, he-128000, ye-128000, name_token
end

-- ============================================================
--  名前エンコード / デコード (6bitスロット使用)
--  0=PAD, 1=START, 2=END
--  3~12='0'~'9', 13~38='a'~'z', 39='_'
--  使用可能: 0-9 a-z _  大文字は小文字変換、その他リジェクト
-- ============================================================
NAME_PAD   = 0
NAME_START = 1
NAME_END   = 2

function nameCharToToken(c)
	local b=c:byte()
	if b>=48 and b<=57  then return b-48+3  end
	if b>=97 and b<=122 then return b-97+13 end
	if b==95             then return 39      end
	return nil
end

function tokenToNameChar(t)
	if t>=3  and t<=12 then return string.char(t-3+48)  end
	if t>=13 and t<=38 then return string.char(t-13+97) end
	if t==39            then return '_'                 end
	return nil
end

function buildNameTokens(name)
	name=name:lower()
	local tokens={NAME_START}
	local count=0
	for i=1,#name do
		if count>=10 then break end
		local t=nameCharToToken(name:sub(i,i))
		if t then
			tokens[#tokens+1]=t
			count=count+1
		end
	end
	tokens[#tokens+1]=NAME_END
	return tokens
end

function getIffDisplayName(player)
    -- IFF の名前プロトコルは英小文字・数字・_ の最大10文字なので、
    -- PopupScreen と異なり [VIP] は使わず vip_ 接頭辞で識別する。
    return isVipPlayer(player) and 'vip_' .. (player.name or '') or (player.name or '')
end

function refreshIffNameTokens()
    g_name_tx = {}
    for _, player in pairs(g_players) do
        if player.alive and player.vehicle_id >= 0 then
            g_name_tx[player.vehicle_id] = { tokens = buildNameTokens(getIffDisplayName(player)), idx = 1 }
        end
    end
end

function getVehicleSeat(vehicle_id)
	local LOADED_VEHICLE_DATA, success = server.getVehicleComponents(vehicle_id)
	if success then
		if LOADED_VEHICLE_DATA.mass > 0 then
			for _, seat in ipairs(LOADED_VEHICLE_DATA.components.seats) do
				local seat_name = tostring(seat.name or '')
				local seat_name_lower = string.lower(seat_name)
				local is_excluded = string.find(seat_name_lower, 'passenger', 1, true)
					or string.find(seat_name_lower, 'padded', 1, true)
					or string.find(seat_name_lower, 'harness', 1, true)
				if not is_excluded then
					local vx, vy, vz = seat.pos.x, seat.pos.y, seat.pos.z
					DATA, success = server.getVehicleSeat(vehicle_id, vx, vy, vz)
					if success and (DATA.seated_peer_id == -1) then
						local seat_info = {
							name = seat.name,
							vehicle_id = vehicle_id,
							voxel_position = { x = vx, y = vy, z = vz }
						}
						return seat_info
					end
				end
			end
		end
	end
end


function calcPopupHeight(peer_id, vehicle_id)
    local y_min = 3
    local y_max = g_savedata.damage_popup_max_height

    local player_mat, pos_ok = server.getPlayerPos(peer_id)
    if not pos_ok or player_mat == nil then return y_max end
    local px, py, pz = matrix.position(player_mat)

    local veh_mat, veh_ok = server.getVehiclePos(vehicle_id)
    if not veh_ok or veh_mat == nil then return y_max end
    local vx, vy, vz = matrix.position(veh_mat)

    local dist = math.sqrt((vx-px)^2 + (vy-py)^2 + (vz-pz)^2)
    local t    = math.max(0.0, math.min(1.0, dist / 2000))
    return y_min + (y_max - y_min) * t
end

g_name_tx={}
g_name_rx={}
g_iff_keypad_cache={}  -- {[vid]={[key]=value}}
g_iff_layout_dirty=false  -- true なら次の tick で updateIffLayout() を呼ぶ
g_decoded_names={}
