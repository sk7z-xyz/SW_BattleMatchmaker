# SW_BattleMatchmaker

`SW_BattleMatchmaker` は、Stormworks: Build and Rescue の Weapons DLC を使ったチーム戦を管理するサーバーアドオンです。

遊ぶ人は前半の「ユーザー向けガイド」を読めば参加できます。コマンド・設定・内部処理を確認する開発者やサーバー管理者は、後半の詳細仕様を参照してください。

## 1. ユーザー向けガイド

### このアドオンでできること

- RED / BLUE などのチームに分かれて対戦できます。
- 参加者の Ready 状態、試合時間、勝敗を自動で管理します。
- 自分の車両が登録されると、画面に車両名と HP が表示されます。
- 補給所から装備や弾薬を受け取れます。
- 味方の位置や戦闘エリアをマップで確認できます。
- Admin は CVN-78 空母を 3 つの区画に分けてスポーンできます。

### 試合の簡単な流れ

1. **Standby に参加する**
   通常は短縮コマンドの `?mm j` だけを入力します。これは `?mm join` と同じコマンドで、チーム名を省略すると `Standby` に入ります。運営から直接チームを指定された場合は、`?mm j RED` や `?mm j BLUE` を使います。
2. **チーム分けを待つ**
   参加者が揃ったら、Admin が `?mm sh2`（`?mm shuffle2`）でチーム分けします。引数を省略した場合は2チームです。3チーム以上に分ける場合だけ、`?mm sh2 3` のようにチーム数を追加します。
3. **車両を登録する**
   自分の車両をスポーンするか、使用する車両の座席に座ります。画面に車両名と HP が出れば登録完了です。
4. **開始地点へ移動する**
   必要なら短縮コマンドの `?mm o`（`?mm order`）で、登録車両を自分の前へ呼び出します。
5. **準備完了にする**
   準備ができたら短縮コマンドの `?mm r`（`?mm ready`）を実行します。Ready を取り消すコマンドは `?mm wait` です。
6. **試合開始**
   全員が Ready になると、5 秒のカウントダウンと旗の配置処理が完了してから試合が始まります。Admin は `?mm s`（`?mm start`）で強制開始を試みられます。
7. **試合終了**
   制限時間になるか、生存しているチームが 1 つ以下になると終了します。

操作が分からないときは `?mm` で使用可能なコマンドを確認できます。

### 人数差とバランス

参加人数が奇数の場合、2チーム戦ではどちらか一方が 1 人多くなり、人数が多いチームが有利になりやすくなります。
以前の `?mm sh2`（`?mm shuffle2`）は余り人数を RED 側へ固定配分していたため、たとえば 5 人なら RED 3 人、BLUE 2 人となり、RED が人数面で有利でした。
現在の `?mm sh2` は余り人数をランダムなチームへ配分するため、奇数人数による人数差は残っても、RED が固定で有利になることはありません。過去のチーム編成も考慮して偏りを抑えます。なお、単純シャッフルの `?mm sh`（`?mm shuffle`）は現在も RED から順に配分します。`?mm sh` は履歴を考慮しないため、前回と同じチーム・同じ味方が続く可能性を抑えられず、プレイヤーの入れ替わりが少なくなる場合があります。

### 画面の見方

| 表示 | 意味 |
| --- | --- |
| `Wait` | 試合前・準備待ち |
| `Ready` | 試合前・準備完了 |
| `Alive` | 試合中・生存 |
| `Unlinked` | 試合中・有効な車両が未登録（開始前からの参加者も含む） |
| `Logout` | 試合中にログアウト中 |
| `Dead` | 死亡・車両撃破済み |

既定の通常表示（`player_status=0`）では、チーム、プレイヤー名、状態、登録車両名、HP が表示されます。Admin が `?mm set player_status 1` を実行すると、チーム名と `名前|HP` の一覧を表示するコンパクト表示へ切り替わります。車両がないプレイヤーの HP は `-----` と表示します。

試合中にログアウトしても情報は保持され、同じ Steam アカウントで戻ると試合へ復帰します。ただし、ログアウト中は勝敗判定上の生存者には数えられません。

### プレイヤーがよく使うコマンド

| コマンド | 用途 |
| --- | --- |
| `?mm` | 使用できるコマンドと現在設定を表示 |
| `?mm join (チーム名)` / `?mm j (チーム名)` | チームへ参加。省略時は Standby |
| `?mm leave` / `?mm l` | チームから離脱 |
| `?mm ready` / `?mm r` | 準備完了にする |
| `?mm wait` | Ready を取り消す |
| `?mm order` / `?mm o` | 登録車両を自分の前へ呼び出す |
| `?mm remove` / `?mm rm` | 登録車両のグループを削除 |
| `?mm sit (vehicle_id)` | 登録車両または指定車両の空席へ座る |
| `?mm supply` | 自分用の補給所を設置 |
| `?mm delete_supply` | 自分用の補給所を削除 |
| `?mm give` | 基本装備を受け取る |
| `?mm tp` | 自チームの空母があれば艦橋へ、なければ割り当てられた旗へ移動 |
| `?mm die` | 試合中に自分を死亡状態にする |
| `?mm reset_ui` | 画面表示を作り直す |

通常のプレイヤーコマンドには Auth が必要です。多くのワールドでは参加時に自動付与されます。

### 短縮コマンド一覧

短縮コマンドでも通常コマンドと同じ引数を指定できます。

| 権限 | 通常コマンド | 短縮コマンド |
| --- | --- | --- |
| Auth | `?mm join` | `?mm j` |
| Auth | `?mm leave` | `?mm l` |
| Auth | `?mm ready` | `?mm r` |
| Auth | `?mm order` | `?mm o` |
| Auth | `?mm remove` | `?mm rm` |
| Admin | `?mm shuffle2` | `?mm sh2` |
| Admin | `?mm start` | `?mm s` |
| Admin | `?mm flag` | `?mm f` |
| Admin | `?mm swap_flag` | `?mm sf` |
| Admin | `?mm shuffle` | `?mm sh` |
| Admin | `?mm shuffle_airbase` | `?mm sa` |
| Admin | `?mm shuffle_ground_base` | `?mm sg` |
| Admin | `?mm debug_ground_base` | `?mm dgb` |
| Admin | `?mm SJAC` | `?mm sjac` |
| Admin | `?mm SGAC` | `?mm sgac` |
| Admin | `?mm battle_mode` | `?mm bm` |

### 補給の使い方

`?mm supply` で自分の前に補給所を設置できます。補給所のボタンからチーム参加、装備取得、装備解除ができます。試合が始まると補給所は自動で削除されます。

弾薬は、車両や拠点にある次の名前のボタンから受け取ります。

| 種類 | ボタン名の例 |
| --- | --- |
| Machine Gun | `MG_K`、`MG_AP`、`MG_I` |
| Light Auto Cannon | `LA_K`、`LA_HE`、`LA_F`、`LA_AP`、`LA_I` |
| Rotary Auto Cannon | `RA_K`、`RA_HE`、`RA_F`、`RA_AP`、`RA_I` |
| Heavy Auto Cannon | `HA_K`、`HA_HE`、`HA_F`、`HA_AP`、`HA_I` |
| Battle Cannon | `BS_K`、`BS_HE`、`BS_F`、`BS_AP`、`BS_I` |
| Artillery Cannon | `AS_HE`、`AS_F`、`AS_AP` |

弾薬を受け取る前に、大型装備スロットを空にしてください。

### ゲームモード

| モード | プレイヤー向けの違い |
| --- | --- |
| SJAC | `?mm sjac` で適用するプリセット。車両の最大 HP は 50、ネームプレートは表示になります。 |
| SGAC | `?mm sgac` で適用する地上戦向けプリセット。車両の最大 HP はボクセル数に応じて 2000～7000、ネームプレートは非表示になります。 |
| SGAC + CENTER | SGAC コマンドが選択する CENTER モードです。RED / BLUE 旗の配置時などに中央へ安全エリアを作成し、試合中にエリアが徐々に狭くなります。 |

HP は VIP 倍率を適用する前の値です。ネームプレートの違いは SJAC / SGAC コマンドが適用する既定プリセットの差です。Admin が `nameplate_enabled` を変更した場合は、その設定が次回の試合開始時に使われます。

SGAC + CENTER では、マップの `BattleArea` 円内に留まってください。境界へ近づくと距離警告が表示され、エリア外の登録車両は砲撃を受けます。

### 困ったときは

- **画面左の一覧が出ない**: `?mm reset_ui`
- **車両名や HP が出ない**: チーム参加後に、座席のある車両へ一度座ってください。
- **`order` で車両が見つからない**: 車両が登録されているか確認してください。WebMap 連携時は保存済み車両の復元を試みる場合があります。
- **コマンドが Permission denied になる**: Auth または Admin 権限が必要です。
- **Ready を取り消したい**: `?mm wait`
- **補給所を消したい**: `?mm delete_supply`

## 2. 開発者・サーバー管理者向け仕様

以下は [`script.lua`](./script.lua) Version 1.6.3 を正本とした詳細仕様です。公開コマンド 46 件、変更可能設定 35 件、状態遷移、アドオン部品、外部連携をコードの実挙動に合わせて記載しています。

### 必要条件とアドオン構成

- Stormworks: Build and Rescue
- Weapons DLC
- 本アドオンの `playlist.xml`、`script.lua`、同梱の `vehicle_*.xml`
- WebMap 連携を使う場合のみ、アドオン名が `WebMap` の WebMap アドオン

ワールド作成時に本アドオンを有効化してください。既定値の多くはアドオンプロパティから変更できます。既存ワールドでは `g_savedata` の値が優先され、未保存の項目だけが現在の既定値で補完されます。

同梱アドオンには、スクリプトが検索する `name=supply`、`name=flag`、`name=flag_red`、`name=flag_blue`、`name=flag_center`、`name=iff_sender`、`name=alt` の各コンポーネントが含まれています。

スクリプト初期化時は、保存済みの補給オブジェクトと旗を削除し、燃料・弾薬無限を含む待機中のゲーム設定を適用し、UI を作成し直します。新規ワールド作成時だけ固定 4 地点の IFF 送信機を作成します。その後、WebMap 検出と航空基地座標の解決を行います。

### CVN-78 空母

このアドオンには、Admin コマンドで単独スポーンする CVN-78 空母と、海上へ配置された RED / BLUE 旗に連動する空母があります。どちらもアドオンロケーション `aircraft_carrier` の車両コンポーネント ID `13`（船尾）、`15`（中央）、`14`（艦首）を使います。区画の編成・相対位置は `playlist.xml` と `script.lua` の両方に定義されています。RED / BLUE は各 1 隻までで、CENTER とデバッグ旗は空母を作りません。

#### 必要なファイル

空母を使用する場合は、次のファイルとフォルダを一式として保ちます。

- `playlist.xml` と `script.lua`
- `vehicle_13.xml`、`vehicle_14.xml`、`vehicle_15.xml` と、それぞれに対応する `vehicle_13/`、`vehicle_14/`、`vehicle_15/` フォルダ
- `CVN78_Carrier_Components` mod 一式（`mod.xml`、`manifest.json`、`mod.png`、`data/components/`）。元ファイルは [SJAC_AirCareer](https://github.com/sk7z-xyz/SJAC_AirCareer) の `runtime-assets/mod/` にあり、本リポジトリには含みません

`playlist.xml` はロケーション `aircraft_carrier` から 3 つの車両 XML を参照します。各車両 XML のコンポーネント名（`c` 要素の `d` 属性）は mod の定義を参照し、manifest は vehicle ID ごとの必要コンポーネントと定義ファイルを対応付けています。同名フォルダ内の `.bin` ファイルも各車両 XML と一緒に必要なアセットです。ファイル名やフォルダ名を変えず、相対構成を保ってください。

このリポジトリだけからは、利用環境での Stormworks の mod・ミッション導入先やインポート手順を確定できません。上記一式を保ったうえで、利用環境で確立済みのアドオン／mod 導入手順に従ってください。特定の導入先パスへのコピーは本書では指定しません。

#### 空母 HP

空母はダメージを受けます（出現時に無敵を解除）。耐久はアドオン側の空母 HP で管理し、最大値は `carrier_hp`（初期値 30000）です。`?mm set carrier_hp <値>` で変えた最大値は、試合終了時または次の試合開始時（または空母の出し直し時）から使われます。

- 試合中の被弾だけを数えます。
- 空母へのダメージは、ゲームが通知した値の 60 倍で計算します。そのため HP 30000 は、通知値の合計 500 で撃沈される耐久です。
- CIWS（台座と旋回部）へのダメージは 1/10 で数えます。CIWS は部品が多く、同じ 1 発でも厚さ 1 ブロックの船体の約 10 倍のダメージが出るためです。端数は次の tick へ持ち越します。
- 1 tick に減る HP の上限は `max_damage` の 60 倍です。`max_damage` は通知値に対する上限のため、同じく 60 倍にしています。
- 被弾すると、当たった区画の上に `ダメージ|残HP%` のポップアップを表示します（`damage_popup` が有効なとき。表示距離と最小値は登録車両と同じ設定、120 tick 蓄積・表示）。
- 出現時と試合開始時に最大値へ戻ります。
- 既存ワールドの保存値が 60000 の場合は、読み込み時に一度だけ 30000 に変更します。旧単位の初期値 3000 も 60000 を経て 30000 に移行します。それ以外の値と、移行後に設定した値は維持します。
- 試合終了時（中止・時間切れを含む）に、手動空母と旗連動空母の全区画を `server.resetVehicleState` で修復し、HP も最大値へ戻します。`swap_flag` 時にも HP が減った空母を修復します。リセット中は船体が一瞬消えるため、甲板上の車両は水没することがあります。試合開始時には修復しません。
- 0 になると撃沈扱いになり、その空母の CIWS が止まります。試合終了時または `swap_flag` の修復時に HP と CIWS が戻ります。
- 試合中に RED / BLUE の連動空母が撃沈されると、そのチームは生存者がいても敗北します（VIP 撃破と同じ扱い）。両チームの空母が同じ tick に沈んだ場合は引き分けです。手動の `?mm carrier` 空母はチームを持たないため勝敗に影響しません。
- 左上のチーム表示（RED / BLUE）に、そのチームの空母があるあいだ `Carrier HP:…` の行を追加します。

#### 空母に刺さったミサイルの削除

空母に当たって船体に刺さったミサイルは、次の tick に自動で削除します。

ゲームからは「何が当たったか」が分かりません。また、通知される被弾位置は当たった部品の原点で、大きな船体パネルでは実際の着弾点から離れた角になります。そのため、被弾したときに空母の周りにある車両を調べ、刺さったミサイルらしいものを選んで削除します。**チーム（敵・味方）は判定に使いません。** 味方が撃ったミサイルが自分の空母に刺さった場合も削除します。

削除するのは、次のすべてに当てはまる車両です。

1. 被弾位置から 40 m 以内にある
2. 座席がない（ミサイルには座席がない）
3. 止まっている（1 tick の移動が 0.5 m 未満。刺さると空母と一緒に止まるため）

次の車両は削除しません。

- 空母の区画と旗（旗と一緒に動く部品を含む）
- IFF 送信機（固定 IFF と旗用 IFF）
- 登録車両（チームに参加したプレイヤーが座った車両。敵・味方を問わない）
- 座席のある車両（誰も乗っていない機体を含む）
- 上の 2 つの機体の部品。折りたたみ翼や脚のように動く部品は、ゲーム上は座席のない別の車両ですが、機体本体から 50 m 以内にあるものは機体の一部とみなして残します。発射したミサイルは機体から離れているため、この扱いになりません

被弾したときにまだ動いている候補（続けて飛んでくる弾など）は、最大 300 tick 見張ります。止まったら削除し、40 m より遠くへ離れたら（外れた弾）見張りをやめます。

#### レーダーへの反応

空母は静的車両のため、そのままではレーダーに映りません。中央区画 `vehicle_15` の左右舷側 2 か所に、ピボットの先へ質量 10 万の MOD ブロック（`sk_cvn78_radar_mass_v1`）を取り付けており、これがレーダーに反応します。

#### Admin コマンドでの操作

| コマンド | 説明 |
| --- | --- |
| `?mm carrier` | チーム旗とは独立した手動スポーンです。プレイヤー実行時は約 300 m 前方へスポーン要求を出します。`?mm carrier x z (heading) (y)` では X/Z 座標を指定し、heading は度数、Y 原点は既定値 20 m です。X と Z は両方指定するか、両方省略します。 |
| `?mm delete_carrier` | `?mm carrier` で手動スポーンした空母だけを削除します。RED / BLUE 旗に連動する空母は、対応する旗の削除または再配置で管理します。 |
| `?mm carrier_ciws on\|off (RED\|BLUE\|MANUAL)` | 空母 CIWS を切り替えます。対象は大文字で指定し、省略時はスポーン済みの全空母です。撃沈中の空母へ指定した内容は HP が戻ったときに適用します。 |

これらのコマンドは Admin 専用です。サーバーコンソールから `?mm carrier` を実行するときは座標が必要です。プレイヤーが座標を省略して手動スポーンする場合は、実行者の視線の水平方向を向きに使います。コマンド実行時にスクリプトは指定ロケーションと 3 つのコンポーネント ID を確認し、全区画の `onVehicleLoad` 通知後に `CVN-78 ... loaded.` を実行者へ通知します。未ロードの区画がある間は通知されません。

#### RED / BLUE 旗に連動する空母

RED / BLUE 旗を手動または自動配置する際、配置先のタイル名が空（海タイル）または地表高度が 0 m 未満なら、指定 X/Z を連動空母の原点として空母を配置します。指定 Y は使わず、手動空母と共通の既定 Y 原点 20 m を使います。向きは配置要求時点の水平視線を保持し、コンソールなど実行者の視線がない場合は 0 度です。旗は艦橋より後方・右舷側を暫定配置先とし、現在のローカル X/Z は (30, -120) です。実機での正確な位置関係は未確認です。

海タイル以外では高度チェッカーの結果を待ちます。600 tick で取得できなければ指定 Y へ通常の旗を配置します。X/Z のみ指定した陸上配置では、地表高度 +10 m を旗の配置原点に使います（測定できない場合は Y=0）。マップ表示は甲板上の旗位置を参照し、`?mm tp` は空母の艦橋内へ移動します。

同じチームの旗を再配置すると、そのチームの空母も置き換わります。RED と BLUE はそれぞれ 1 隻を管理し、CENTER 旗やデバッグ旗からは空母を作りません。旗を削除すると対応する連動空母も削除します。`swap_flag` は RED / BLUE の割り当てを交換しますが、空母の位置は移動しません。空母の所有チーム、HP、`tp` 先は旗と一緒に入れ替わります。手動の `?mm carrier` 空母はこの連動管理と別枠です。

アドオンの読み込み時と終了時（`onCreate` / `onDestroy`）にも旗を消去するため、連動空母はワールドの再読み込みをまたいで残りません。手動スポーンの空母は残ります。

#### 空母 CIWS

空母の 5 基の CIWS（A / B: 船尾 `13`、F: 中央 `15`、D / E: 艦首 `14`）は、スクリプトが目標を割り当てて車両の keypad へ書き込みます。スポーン時に自動で有効になり、`?mm carrier_ciws` で切り替えられます。試合状態では止まらないため、待機中も作動します（空母 HP の減少は試合中だけです）。

- **味方の判定**: 連動空母は旗のチーム、手動空母はスポーン時点の実行者のチームを味方とします。味方の車両と同じグループの車両は撃ちません。手動空母をコンソールまたはチーム未所属で出現させると味方チームがなく、登録車両も目標になります。空母の区画と旗は常に対象外です。
- **飛来物の迎撃**: 空母から 4,000 m 以内、接近速度 15 m/s 以上で、20 秒以内に最接近距離 300 m 以下を通る目標を迎撃します。空母の向きを基準に各基の自舷側へ向いた ±75°、俯角 5° までを通常の射界とします。
- **目標の割り当て**: できるだけ多くの目標へ別々の基を割り当て、余った基で脅威の高い目標を補強します。反対舷の基は、その目標を撃てる基がすべて交戦中のときだけ、基ごとの仰角条件を満たす範囲で支援します。
- **航空機への射撃**: 上記の目標がないときだけ行います。甲板より 8 m 以上高く、650 m 以内、速度 20〜200 m/s、弾の飛翔時間 1 秒以内、予測誤差 6 m 以内の目標が条件です。対象は他チーム（Standby を除く）の登録車両と、座席を持つ未登録の車両です。
- **撃沈時**: HP が 0 になると射撃を止めます。

各基の keypad 名には基の名前が入ります（`CIWS_A_TGT_X` など）。値は発射機側の FCS に合わせて Y / Z を入れ替えています。目標がない基の keypad は 6 つとも 0 にします。

| keypad（A 基の例） | 値 |
| --- | --- |
| `CIWS_A_TGT_X` / `CIWS_A_VX` | 目標の世界 X 座標 / X 速度 |
| `CIWS_A_TGT_Z` / `CIWS_A_VZ` | 目標の高度 / 鉛直速度 |
| `CIWS_A_TGT_Y` / `CIWS_A_VY` | 目標の世界 Z 座標 / Z 速度 |

#### 注意

- 空母は船尾・中央・艦首の 3 つの静的車両として配置し、区画ごとに状態を保持します。手動スポーン空母とチーム連動空母は別に管理します。手動空母を追加する場合は、既存の手動空母を `?mm delete_carrier` で削除してください。
- 海タイル判定、地表高度判定、視線方向、各旗から空母への相対位置は、ゲーム内でのスポーン・接続・衝突・浮力・表示と合わせて確認が必要です。特に車両の Y 原点と `spawn_local_offset` の実動作は未検証です。ローカル座標 (30, -120) は調整中の値です。
- スクリプトは空母区画のロード時に通常のプレイヤー車両の自動登録処理をスキップします。
- `playlist.xml` 内のロケーション名・component ID と `script.lua` の対応表を変える場合は、両方の整合を保ってください。

### 権限モデル

| 表記 | 実行条件 |
| --- | --- |
| 全員 | Auth / Admin を要求しない |
| Auth | Auth または Admin が必要 |
| Admin | Admin が必要 |

`auto_auth=true` の場合、参加時に Auth がないプレイヤーへ自動で Auth を付与します。Admin はすべての Auth コマンドも実行できます。

### チームとプレイヤー状態の詳細

- 標準チームは `RED`、`BLUE`、`PINK`、`YLW` です。
- `r`、`R`、`red` は `RED`、`b`、`B`、`blue` は `BLUE` に正規化されます。
- その他のチーム名は大文字化され、チーム名省略時は `Standby` です。
- `Standby` も Ready 数、チーム数、勝敗判定上の通常チームとして扱います。
- `join` と `leave` は試合中も使えます。試合中に新しく参加するか、撃破後に `join` し直すと、有効な車両が紐付くまで `Unlinked` になります。自動リンクが有効な状態での車両スポーン、登録可能な車両への着席、WebMap からの車両復元で参戦できます。参加前にスポーンした有効な車両が `join` 時に自動リンクされた場合は、その時点で参戦します。
- 全参加者が Ready かつ 2 チーム以上なら 300 tick のカウントダウンを開始します。Admin の強制開始では 1 チームでも開始できます。カウントダウン終了時に高度測定中の旗がある場合は、配置処理が完了するまで開始を待ちます。
- 全参加者の 50% 以上が Ready になると、未 Ready の生存者へ 20 秒ごとに催促し、移動ポップアップを最大 8 枚まで追加します。

試合中は、プレイヤー自身の死亡、`die`、登録車両の HP 0、水没、デスポーンで死亡状態になります。同じ車両に複数の生存者が紐付く場合、1 人の `die` だけでは車両を撃破しません。車両自体が撃破された場合は紐付く全員を死亡扱いにします。

勝敗判定では、接続中かつ生存中で、車両登録待ちを終えたプレイヤーを数えます。試合開始時点の参加者は、車両が未登録で `Unlinked` と表示されていても生存者として数えます。参戦済みの VIP が撃破されたチームと、連動空母が撃沈された（空母 HP 0）チームは生存者 0 として扱います。生存チームが 1 チームなら勝利、0 チームなら引き分けです。参加者情報が 0 件なら中断します。時間切れは `TimeUp` で終了し、勝利チームを再計算しません。

試合中のログアウトではチーム、Alive、車両 ID、車両 HP を SteamID64 キーで保持します。Logout は勝敗判定の生存者に含めませんが、登録車両のダメージと水没は処理します。同じ SteamID64 で戻ると新しい `peer_id` へ状態を移します。試合外のログアウトは `leave` と同じで、試合終了時に残った Logout 情報は削除します。

### 試合開始時・終了時の処理

#### 試合開始時

- 制限時間を `game_time` 分に設定
- 参加者の Ready を解除
- 補給オブジェクトをすべて削除
- 三人称、ネームプレート、プレイヤーダメージ、標準マップ表示を試合用設定へ変更
- 燃料を有限に設定（`infinite_fuel=false`、SJAC / SGAC 共通）
- IFF 周波数を再生成
- WebMap があれば最大ダメージと SJAC / SGAC 開始イベントを送信

試合中は残り時間の 1/4 ごとに通知します。タイマーが残り 5 分ちょうどに到達した tick でネームプレートを強制的に有効化し、全車両をマップ表示対象にします。試合時間が最初から 5 分未満の場合、このネームプレート強制処理は通りませんが、独自マップ表示は残り 5 分以下として全対象を表示します。

#### 試合終了時

- 接続中の全キャラクターを蘇生し、HP を 100 に設定
- `auto_standby=true` なら全参加者を `alive=true`、`ready=false` にする
- ログアウト中の参加者を削除
- 三人称、ネームプレート、標準マップ表示を有効化し、車両・プレイヤーダメージを無効化
- `infinite_ammo` を有効化
- 通常終了、時間切れ、試合中の `abort` で燃料を無限に設定（`infinite_fuel=true`）
- `?cleanup` コマンドを発行
- `auto_battle=true` かつ中止ではない場合、自動バトル準備を予約

本スクリプトは試合開始時に `infinite_ammo` を無効化しないため、待機処理で有効になった値はそのままです。

カウントダウン中の `abort` はカウントダウンを停止するだけで、終了処理を呼ばず、燃料設定も変更しません。

### 車両管理

#### 登録条件と所有車両

参加中かつ生存中のプレイヤーについて、次のタイミングで車両を登録します。

- `auto_link_on_spawn=true` のとき、自分がスポーンしたグループの親車両がロードされた時
- `auto_link_on_spawn=true` のとき、チーム参加前に自分がスポーンした最新の親車両（着席中や既に登録済みの車両が優先され、他のプレイヤーが使用中の場合は登録しません）
- 車両の座席へ座った時。この経路は `auto_link_on_spawn` の値に関係なく動作します。別チームの生存プレイヤーがすでに紐付いている車両グループへの着席では、双方の車両の紐付けと WebMap のチーム色を維持します。チームを変更して同乗者が敵チームになった場合、その車両の紐付けは同乗者側に残ります。
- WebMap キャッシュから車両が復元された時

座席のない車両は登録しません。新しい車両を登録すると、そのプレイヤーの現在車両は新しい ID に切り替わります。グループの移動・削除には、登録車両の `group_id` を使用します。

スポーンによる自動登録と `?mm order` は WebMap 復元キャッシュへ車両を登録しますが、単に別車両へ座っただけではキャッシュ登録しません。

#### HP

`adaptive_hp=false` の最大 HP は `vehicle_hp` です。

`adaptive_hp=true` の場合は、登録時に次の式で最大 HP を計算します。

```text
推定HP = ボクセル数 × hp_per_voxel
hp_step > 0 の場合、推定HPを hp_step 単位で切り捨て
最大HP = max(min(推定HP, vehicle_hp), min_hp)
最終的に 1 以上の整数へ変換
```

通常は `vehicle_hp` が Adaptive HP の上限、`min_hp` が下限です。ただし `min_hp > vehicle_hp` の設定では、コード上の計算順により `min_hp` が優先されます。VIP 指定中で車両の所有者が VIP の SteamID64 と一致する場合、計算後の最大 HP に `vip_hp_multiplier` を乗算します。HP 関連設定や弾薬回数を `?mm set` で変更しても、既に登録済みの車両へは通常さかのぼって適用されません。`vip_hp_multiplier` の変更、VIP の指定・解除、`?mm SJAC` / `?mm SGAC` は、対象となる生存中の登録車両の最大 HP を即時再計算します。待機中は現在 HP も新しい最大 HP になります。試合中に VIP 指定などで再計算する場合は、現在 HP が新しい最大 HP を超えているときだけ上限まで切り詰めます。

#### ダメージ・水没・撃破

- 正の `onVehicleDamaged` 値を tick 内で合計し、`max_damage` をその tick の上限として HP から減算します。
- HP 減算は試合中だけです。`max_damage=0` では HP ダメージが 0 に制限されます。
- `sunk_depth>0` の場合、車両 Y 座標が `-sunk_depth` より下になると撃破扱いです。この判定は試合外でも動作します。
- 撃破時は威力 `0.17` の爆発を発生させ、Tooltip を `Destroyed` にします。
- `gc_vehicle=true` の場合、撃破状態になってから 60 tick 後（通常約 1 秒）に車両グループを削除します。
- 車両が外部要因でデスポーンした場合も登録解除され、試合中なら紐付くプレイヤーを死亡扱いにします。

#### 車両上ポップアップ

- チームメンバーには、所有プレイヤー名と自分からの距離 km を常時表示します。所有者本人には名前を表示しません。
- `damage_popup=true` の場合、`min_damage_popup` 以上の蓄積ダメージと残 HP 率を表示します。
- 味方用ダメージは 180 tick、その他の閲覧者用は 120 tick 蓄積・表示します。
- 表示距離は `damage_popup_distance` です。
- 高さは距離 0 m で 3 m、距離 2,000 m で `damage_popup_max_height` となる線形補間です。

### マップ表示

`show_friends=true` かつプレイヤーが生存中の場合、登録車両またはキャラクターをチーム色で表示します。

- 同じチームの閲覧者には表示します。
- 自分のアイコンは通常の不透明度、他者は半透明です。
- Logout 中は車両だけを半透明表示します。表示対象は同じチームの閲覧者、未参加の閲覧者、または残り時間が 5 分以下の全閲覧者です。
- Matchmaker に未参加の閲覧者には全対象が表示されます。
- 残り時間が 5 分以下になると、敵を含む全対象を表示します。

待機中は Stormworks 標準のプレイヤー・車両マップ表示を有効化し、試合中は無効化します。

### ゲームモード詳細

#### SJAC / SGAC プリセット

`?mm SJAC` と `?mm SGAC` は、モードフラグだけでなく関連設定と既存車両の最大 HP をまとめて変更します。カウントダウン中と試合中（Pause 中を含む）は使用できません。

| 項目 | SJAC | SGAC |
| --- | ---: | ---: |
| `game_mode_sjac` | `true` | `false` |
| `battle_mode` | 0 | 1 |
| `vehicle_hp` | 50 | 7000 |
| `adaptive_hp` | `false` | `true` |
| `min_hp` | 50 | 2000 |
| `hp_per_voxel` | (変更しない) | 3.5 |
| `max_damage` | 1000 | 3000 |
| `sunk_depth` | 1 | 5 |
| `game_time` | 15 | 15 |
| `damage_popup_max_height` | 15 | 15 |
| `nameplate_enabled` | `true` | `false` |
| `infinite_batteries` | `true` | `false` |
| WebMap `ground_mode` | `false` | `true` |

`vehicle_hp` は SJAC では固定の最大 HP、SGAC では Adaptive HP の上限です。SGAC の基準最大 HP はボクセル数から計算し、2000～7000 に収めます。VIP 車両には、この値へ `vip_hp_multiplier` を適用します。

モードコマンドは `battle_mode` の値も変更しますが、CENTER 旗の更新処理は呼びません。CENTER 旗の作成・削除を反映するには、`?mm battle_mode 0|1` または `?mm set battle_mode 0|1` を実行するか、RED / BLUE 旗を再配置します。

`?mm set game_mode_sjac true|false` はフラグ 1 個だけを変更し、このプリセット処理は実行しません。通常は `?mm SJAC` / `?mm SGAC` を使用してください。

新規ワールドでアドオンプロパティ `Game Mode SJAC:True SGAC:False` が `false` の場合、初期化時に SGAC プリセットを適用します。

#### Battle Mode 0: 通常

`battle_mode=0` は通常モードです。縮小戦域、境界警告、境界砲撃を使用しません。`?mm battle_mode 0` または `?mm set battle_mode 0` で設定すると、CENTER 旗も削除します。

#### Battle Mode 1: CENTER 縮小戦域

`?mm battle_mode 1` または `?mm set battle_mode 1` で設定すると、RED / BLUE 両方の旗割り当てがある場合に、その中点へ `CENTER` 旗を配置します。`battle_mode=1` で RED / BLUE 旗を配置した場合も CENTER を更新します。実際の縮小・警告・砲撃は SGAC、試合中、`battle_mode=1` のすべてを満たす場合だけ動作します。

- 初期半径は `max(300, RED-BLUE間距離 ÷ 2 × 1.5)` m です。
- 試合時間全体を使って 300 m まで線形に縮小します。
- CENTER のマップ円は 60 tick ごとに更新します。
- CENTER 上空 1,000 m の表示に、中心距離、現在半径、境界までの距離、境界到達予想時間をプレイヤー別に表示します。
- 境界まで 75 m 以下になると、最短方向と登録車両の前方進路上の交点へ警告を表示します。
- 境界付近では円周上に威力 `0.2` の爆発を確率発生させます。
- 戦域外では、生存プレイヤーの登録車両へ 1 tick あたり 1/40 の確率で威力 `0.2` の爆発を発生させます。
- Logout 中の生存者はプレイヤー位置の代わりに登録車両位置で監視します。

CENTER の地表高度は、RED-BLUE 間の水平距離が 6,000 m 未満の場合に `name=alt` の高度チェッカーと `alt` ダイヤルで測定します。600 tick 以内に取得できなければ RED / BLUE 高度の中間値へフォールバックし、`flag_center` のピボット補正として地表から 27 m 上へ配置します。距離が 6,000 m 以上の場合は高度チェックを行わず、汎用の `flag` コンポーネントを CENTER として Y=0 へ直接配置します。

### 全コマンド仕様

引数表記は `[必須]`、`(任意)` です。`?mm` だけを実行すると、自分が実行可能なコマンド一覧と現在の 35 設定値を表示します。

#### 全員が実行可能

| コマンド | 短縮コマンド | 説明 |
| --- | --- | --- |
| `?mm iff create` | なし | 現在位置へ IFF 送信機を 1 台追加します。 |
| `?mm iff create all` | なし | 固定 IFF 送信機を全削除し、固定 4 地点へ再配置します。北極判定はせず、旗(空母)用の IFF には触れません。 |
| `?mm iff delete` | なし | プレイヤーに最も近い IFF 送信機を 1 台削除します。 |
| `?mm iff delete all` | なし | 固定 IFF 送信機をすべて削除します。旗(空母)用の IFF は削除しません。 |
| `?mm iff list` | なし | IFF 送信機の vehicle ID と座標一覧を表示します。旗(空母)用の IFF も `Flag IFF senders` として表示します。 |

IFF 5 コマンドには、現行 `script.lua` 上で Auth / Admin 条件がありません。

#### Auth コマンド

| コマンド | 短縮コマンド | 説明・制約 |
| --- | --- | --- |
| `?mm join (チーム名) (peer_id)` | `?mm j (チーム名) (peer_id)` | チームを作成・参加します。省略時は Standby。試合中も実行可能です。Admin だけが対象 `peer_id` を指定できます。 |
| `?mm leave (peer_id)` | `?mm l (peer_id)` | チームから離脱します。試合中は勝敗再判定を予約します。Admin だけが対象 `peer_id` を指定できます。 |
| `?mm die (peer_id)` | なし | 試合中だけ対象を死亡状態にします。Admin だけが対象 `peer_id` を指定できます。 |
| `?mm ready (peer_id)` | `?mm r (peer_id)` | 試合前だけ Ready にし、死亡状態なら生存へ戻します。Admin だけが対象 `peer_id` を指定できます。SGAC では実行者の大型装備スロットが空または Torch の場合、Torch を 400 使用量で設定します。 |
| `?mm wait (peer_id)` | なし | 試合前だけ Wait にし、死亡状態なら生存へ戻します。Ready 解除時はカウントダウンを止めます。Admin だけが対象 `peer_id` を指定できます。 |
| `?mm order` | `?mm o` | 生存中の登録車両グループを正面 8 m・上方 2 mへ移動します。試合中は `order_enabled=false` かつ非 Pause のときだけ禁止です。車両がなければ WebMap キャッシュ復元を試みます。チーム未参加でも、自分でスポーン（または復元）した車両なら使えます（下記「チーム未参加での order / remove」）。 |
| `?mm remove` | `?mm rm` | 自分の登録車両グループを即時デスポーンします。チーム未参加でも、自分でスポーン（または復元）した車両なら使えます。 |

| `?mm supply` | なし | 正面 8 m・上方 1 mへ自分用補給オブジェクトを配置します。1 人 1 台で、再実行時は旧オブジェクトを置換します。試合中は Admin だけ実行可能です。 |
| `?mm delete_supply` | なし | 自分用の補給オブジェクトを削除します。 |
| `?mm reset_ui` | なし | 全 UI ID を取り直し、ポップアップ、補給・旗・車両表示を再登録します。通知は全員へ送られます。 |
| `?mm sit (vehicle_id)` | なし | 指定車両、または省略時は自分の登録車両の空席へ着席します。名前に `passenger`、`padded`、`harness` を含む座席は除外します。 |
| `?mm give` | なし | FlashLight、Binoculars、Compass、NightVision、FirstAidKit をスロット 2～6 へ設定します。参加時にも同じ基本装備を自動配布します。 |
| `?mm airports_list` | なし | 組み込み航空基地の件数、tile、名前、X/Z 座標を表示します。 |
| `?mm tp` | なし | 所属チームの空母があれば艦橋内（前方の窓際）へ、なければ割り当てられた旗座標へテレポートします。生死や試合状態による制限はありません。 |

#### チーム未参加での order / remove

チームに参加していないプレイヤー（観戦者）も `?mm order` と `?mm remove` を使えます。

- 対象は、自分でスポーンした車両か WebMap から復元した車両のうち、最後の 1 台だけです。SteamID64 ごとに記録します。
- 観戦中に乗っただけの車両は対象になりません。
- 他の参加者に紐付いた車両、debug1 の擬似プレイヤーの車両、自分以外の人が乗っている車両は、動かしたり消したりできません。
- 試合管理（HP・チーム・ステータス表示）には登録しません。
- 自分でスポーンした車両は WebMap キャッシュへ登録します。消したあとも `?mm order` で復元できます。
- 記録はスクリプトの実行中だけ保持します。Lua を再読み込みすると消えます。

#### Admin コマンド

| コマンド | 短縮コマンド | 説明・制約 |
| --- | --- | --- |
| `?mm start` | `?mm s` | 全生存参加者を Ready にし、強制カウントダウンを開始します。 |
| `?mm abort` | なし | カウントダウン中なら停止、試合中なら中止して終了処理を実行します。 |
| `?mm pause` | なし | 試合中の制限時間を停止します。車両・境界など tick 処理全体を止める機能ではありません。 |
| `?mm resume` | なし | Pause 中の制限時間を再開します。 |
| `?mm add_time [分]` | なし | 試合中の残り時間へ正負を含む分数を加算します。 |
| `?mm shuffle (チーム数)` | `?mm sh (チーム数)` | 試合前だけ、2～4 チームへ単純ランダムかつ均等に振り分けます。省略時は 2。 |
| `?mm shuffle2 (チーム数)` | `?mm sh2 (チーム数)` | 試合前かつカウントダウン外だけ実行できる履歴考慮シャッフルです。省略時は 2。2 未満は 2 に補正し、上限は設けていません。 |
| `?mm dismiss [チーム名]` | なし | 試合前かつカウントダウン外で、指定名と完全一致するチームの全員を除外します。 |
| `?mm vip [RED\|BLUE\|OFF] (peer_id)` | なし | RED または BLUE の参加者を VIP に指定します。チーム指定は RED なら `r` / `re` / `red`、BLUE なら `b` / `bl` / `blu` / `blue` も使えます。VIP が撃破されると、その所属チームは敗北扱いになります。VIP のステータスポップアップ名には `[VIP]` を付加します。`OFF` で解除します。VIP 指定は SteamID64 で Lua セッション単位に管理され、初期値は OFF です。 |
| `?mm reset` | なし | 全プレイヤー・登録車両情報を空にし、補給・旗（連動する空母を含む）を削除して終了処理を実行します。手動スポーンの空母は残ります。 |
| `?mm debug1` | なし | 管理中の無人車両を BLUE の疑似プレイヤーとして登録し、HP・ステータスを表示します。実プレイヤー乗車中の車両は除外し、未ロード車両はロード時に再試行します。疑似プレイヤーは Ready 判定、勝敗判定、シャッフルの参加者には含めません。 |
| `?mm clear_supply` | なし | 全補給オブジェクトを削除します。待機中は同時に全旗も削除します。 |
| `?mm flag [名前] (x) (z) (y)` | `?mm f [名前] (x) (z) (y)` | X/Z は両方指定するか両方省略します。省略時は実行者の正面 8 m・上方 9 mを配置候補とします。RED / BLUE の配置先が海タイルまたは地表高度 0 m 未満なら、空母用高度で連動空母と甲板上の旗を配置します。 |
| `?mm swap_flag` | `?mm sf` | RED と BLUE の割り当てと `tp` 用座標を交換します。連動する空母の位置は動かしません。両方の旗が存在する場合だけ実行します。 |
| `?mm delete_flag [名前]` | なし | 指定名を大文字化し、その旗・マップ表示・連動する空母を削除します。 |
| `?mm clear_flag` | なし | 全旗、マップ表示、および旗に連動する空母を削除します。 |
| `?mm set (設定名) (値)` | なし | 設定を変更します。引数なしで設定名と型の一覧を表示します。 |
| `?mm SJAC` | `?mm sjac` | SJAC プリセットを適用します。 |
| `?mm SGAC` | `?mm sgac` | SGAC プリセットを適用します。 |
| `?mm battle_mode [0\|1]` | `?mm bm [0\|1]` | 通常モード 0 / CENTER 縮小戦域 1 を切り替えます。 |
| `?mm airports_resolve` | なし | X/Z が両方 0 または未設定の航空基地を tile 名から再解決します。 |
| `?mm shuffle_airbase (範囲m)` | `?mm sa (範囲m)` | RED / BLUE の航空基地を選び、旗を配置します。省略時 20,000 m。 |
| `?mm shuffle_ground_base` | `?mm sg` | 組み込み地上基地ペアを 1 組選び、RED / BLUE へ割り当てます。 |
| `?mm debug_ground_base` | `?mm dgb` | デバッグ用。全地上基地点と各ペアの CENTER 円を同時表示します。 |
| `?mm carrier` | なし | チーム旗とは独立した手動 CVN-78 を 3 区画でスポーンします。プレイヤー実行では約 300 m 前方、または `x z (heading) (y)` を指定します。 |
| `?mm delete_carrier` | なし | 手動スポーンした空母だけを削除します。旗連動空母は `delete_flag` や旗の再配置で管理します。 |
| `?mm carrier_ciws on\|off (RED\|BLUE\|MANUAL)` | なし | 空母 CIWS を切り替えます。対象を省略すると全空母が対象です。 |

#### VIP

`?mm vip` は Admin 専用です。RED または BLUE の参加者を VIP にし、VIP が撃破された時点でそのチームを敗北扱いにします。通常の 2 チーム戦では、相手チームが即座に勝利します。3 チーム以上では VIP のチームだけが脱落し、残ったチーム同士で試合を続けます。

| 操作 | コマンド | 補足 |
| --- | --- | --- |
| RED の VIP を指定 | `?mm vip red 3` | `r` / `re` / `red` を使用可能。対象 `peer_id` は RED 所属である必要があります。 |
| BLUE の VIP を指定 | `?mm vip blue 5` | `b` / `bl` / `blu` / `blue` を使用可能。対象 `peer_id` は BLUE 所属である必要があります。 |
| VIP を解除 | `?mm vip off` | `OFF` は `peer_id` 不要。旧VIP車両の HP は通常値へ戻ります。 |
| VIP HP 倍率を変更 | `?mm set vip_hp_m 2` | VIP の登録車両の最大 HP を 2 倍にします。既定値は `1`。倍率変更は現在の VIP 車両へ即時適用されます。 |

VIP は `peer_id` ではなく SteamID64 で識別するため、再接続後も同じプレイヤーとして扱います。指定は Lua セッション中維持され、試合終了後も解除されません。ステータスポップアップには `[VIP]` を付加します。IFF の名前送信では形式上の制約により `vip_` を付加し、送信できる名前部分は最大 6 文字です。

### シャッフル仕様

#### `shuffle`

参加者をランダムに取り出し、RED、BLUE、PINK、YLW の順へ循環配置します。人数差は最大 1 人です。履歴を参照しないため、前回と同じチーム・同じ味方が続く可能性があります。Ready は全解除され、既存カウントダウンは停止します。

#### `shuffle2`

- チーム人数差を最大 1 人にします。
- 奇数人数の余りはランダムなチームへ配分します。以前のように RED へ固定配分しないため、RED 固定の人数有利はありません。
- 最新割り当てと同じチームに残る人数を、各チーム人数の 40% を切り上げた数以下にする方向で評価します。
- 直近 4 回の履歴から、同じ組み合わせになったペアへペナルティを加えます。
- 12 回の初期割り当てと各 300 回の交換探索を行い、評価の良い割り当てを採用します。
- 探索に失敗した場合は単純 `shuffle` へフォールバックします。
- 履歴は `g_savedata.shuffle_history` に新しい順で最大 4 回保存します。
- 既定 4 チームを超える指定では `TEAM5`、`TEAM6` のような名前を生成します。

`shuffle2` コマンドは Admin 専用で、試合中またはカウントダウン中には実行できません。チーム数の上限は設けていません。

### 基地と旗

#### 航空基地

| 名前 | Tile | 備考 |
| --- | --- | --- |
| Oneill AirBase | `mega_island_12_6` | 初期化時に座標解決 |
| Harrison AirBase | `mega_island_2_6` | 初期化時に座標解決 |
| CoastGurd Outpost | `island_15` | 初期化時に座標解決 |
| Military Base | `island_34_military` | 初期化時に座標解決 |
| Donkk AirBase | `island_33_tile_33` | 固定 X=-19100, Z=-4700 |
| Multiplayer Island Base | `island_43_multiplayer_base` | 初期化時に座標解決 |
| FJ Warner | `arid_island_26_14` | 初期化時に座標解決 |
| Clarke Airfield | `arid_island_19_11` | 初期化時に座標解決 |
| Ender Airfield | `arid_island_7_5` | 初期化時に座標解決 |

`shuffle_airbase` は最初の基地をランダムに選び、指定範囲内の別基地をランダムに選びます。範囲内候補がなければ最寄り基地を使います。距離 5 km 以下のペアは最大 2 回選び直し、すべて近距離なら試行中で最も遠いペアを採用します。

航空基地の RED / BLUE 旗は、設定された Y が正数なら車両自体を Y=-100 へスポーンします。一方、チーム割り当てには基地テーブルの Y を保持するため、`tp` はその設定 Y を使用します。

#### 地上基地

| ペア | RED (X, Z) | BLUE (X, Z) |
| --- | ---: | ---: |
| 1 | (4000, -6000) | (1300, -3700) |
| 2 | (1500, -8700) | (3000, -10600) |
| 3 | (1100, -9400) | (-200, -12000) |
| 4 | (-5700, -11000) | (-8100, -12000) |
| 5 | (1000, -6120) | (-1300, -5500) |

`shuffle_ground_base` は 5 ペアから 1 組をランダムに選びます。高度チェッカーで地表高度を取得し、RED / BLUE 旗を地表から 10 m 上へ配置します。

#### 旗の仕様と注意

カウントダウン中と試合中（Pause 中を含む）は、旗の配置・交換・削除、基地シャッフル、`debug_ground_base`、SJAC / SGAC の切り替え、`battle_mode` と `game_mode_sjac` の設定変更ができません。各コマンドの別名にも同じ制限が適用されます。`clear_supply` はこの間、補給オブジェクトだけを削除します。

- CENTER の戦闘エリア半径は可変です。`battle_mode=1` では RED-BLUE 間距離から初期半径を計算し、SGAC の試合中は残り時間に合わせて最終半径 300 m まで縮小します。SJAC または試合外では初期半径のまま縮小しません。
- RED は `flag_red`、BLUE は `flag_blue`、CENTER は通常 `flag_center`、その他は `flag` コンポーネントを使用します。
- RED / BLUE / CENTER の旗車両は固定配置です。RED / BLUE は無敵です。
- RED / BLUE を配置するとチーム割り当て座標を更新し、`battle_mode=1` なら CENTER を再作成します。海タイルまたは地表高度 0 m 未満への配置では、チームごとの空母を旗に連動させます（詳細は「CVN-78 空母」を参照）。
- RED-BLUE 間の水平距離が 6,000 m 以上の場合、CENTER は高度チェックを省略し、`flag_center` ではなく汎用の `flag` コンポーネントを Y=0 へ配置します。6,000 m 未満では従来どおり地表高度を測定して `flag_center` を配置します。
- `swap_flag` は RED / BLUE の割り当てと `tp` 用座標を交換します。連動する空母の船体はその場に残ります。CENTER の中点と半径は変わりません。
- `tp` は旗車両そのものではなく、チーム割り当て座標を使います。ただし自チームの空母がある場合は、空母の艦橋内へ移動します。
- `delete_flag`、`clear_flag`、`clear_supply` は旗車両とマップ表示に加え、旗に連動する空母も削除します。RED / BLUE の削除が完了すると、そのチームの `tp` 用割り当ても消去します。空母の削除に失敗した区画は追跡を維持し、同じ削除コマンドで再試行できます。
- 自動バトル有効時の通常終了と `shuffle_ground_base` は、専用処理で RED / BLUE / CENTER の割り当ても消去します。

### 自動バトル

`auto_battle=true` の通常終了後は次の処理を行います。試合を自動開始する機能ではありません。

1. RED / BLUE / CENTER の旗と割り当てを削除します。
2. 30 秒カウント後、`shuffle2(2)` と `shuffle_airbase(20000)` 相当を実行します。
3. さらに 10 秒後、登録車両を撃破状態にし、接続中の参加者を所属チーム旗へテレポートします。
4. 自動処理を終了します。Ready 設定や試合開始は行いません。

`abort` で終了した場合は自動バトル予約を解除します。自動バトル無効時、通常の試合終了は旗割り当てを自動削除しません。

### 弾薬補給仕様

`ammo_supply=true` の場合、次の名前を付けたオン状態のボタンを押すと、大型装備スロットへ弾薬を設定します。大型装備スロットが空でなければ補給しません。

| Weapon Type | Kinetic | High Explosive | Fragmentation | Armor Piercing | Incendiary | 1回の装填数 |
| --- | --- | --- | --- | --- | --- | ---: |
| Machine Gun | `MG_K` | - | - | `MG_AP` | `MG_I` | 50 |
| Light Auto Cannon | `LA_K` | `LA_HE` | `LA_F` | `LA_AP` | `LA_I` | 50 |
| Rotary Auto Cannon | `RA_K` | `RA_HE` | `RA_F` | `RA_AP` | `RA_I` | 25 |
| Heavy Auto Cannon | `HA_K` | `HA_HE` | `HA_F` | `HA_AP` | `HA_I` | 10 |
| Battle Cannon | `BS_K` | `BS_HE` | `BS_F` | `BS_AP` | `BS_I` | 1 |
| Artillery Cannon | - | `AS_HE` | `AS_F` | `AS_AP` | - | 1 |

ボタンが登録車両上にある場合は、その車両の登録時に `ammo_mg`～`ammo_as` から砲種別の残り補給回数を初期化します。

- `0`: 補給不可
- 正数: 補給成功ごとに 1 減少
- `-1`: 無制限。コードは値を `-1` のまま維持します。
- 未登録車両または拠点上のボタン: 回数を消費せず無制限

### 補給オブジェクト仕様

`?mm supply` で 1 人 1 台まで配置でき、再配置、個別削除、ログアウト、全削除、試合開始時に削除されます。マップには `supply` ラベルを表示します。

補給オブジェクトでは次のボタン名を処理します。

| ボタン名 | 動作 |
| --- | --- |
| `Join RED` / `Join BLUE` / `Join PINK` / `Join YLW` | 対象チームへ参加 |
| `Leave` | チーム離脱 |
| `Take Extinguisher` | Extinguisher を大型装備スロットへ設定 |
| `Take Torch` | Torch を大型装備スロットへ設定 |
| `Take Welder` | Welder を大型装備スロットへ設定 |
| `Take FlashLight` | FlashLight を空き小型スロットへ設定 |
| `Take Binoculars` | Binoculars を空き小型スロットへ設定 |
| `Take NightVision` | NightVision を空き小型スロットへ設定 |
| `Take Compass` | Compass を空き小型スロットへ設定 |
| `Take FirstAidKit` | FirstAidKit を空き小型スロットへ設定 |
| `Clear Large Equipment` | スロット 1 を空にする |
| `Clear Small Equipments` | スロット 2～9 を空にする |
| `Clear Outfit` | スロット 10 を空にする |

補給車両に限らず、ボタン名 `?mm die` と `?mm ready` はそれぞれ死亡・Ready 操作として処理します。

### IFF

新規ワールド作成時は、既存 IFF を消して次の 4 地点へ `name=iff_sender` を配置します。

| # | X | Y | Z |
| ---: | ---: | ---: | ---: |
| 1 | 2768 | 5 | -30222 |
| 2 | -20750 | 5 | -30100 |
| 3 | -18855 | 5 | -5100 |
| 4 | 10745 | 5 | -8500 |

#### 旗(空母)に合わせた IFF

IFF アンテナの電波範囲は 20km です。`?mm flag` で RED / BLUE の旗(空母のテレポートを含む)を置いたときと、旗を削除したときに、両方の旗の位置から IFF の配置を毎回計算し直します。今ある旗用 IFF との差分で追加と削除をします。`swap_flag` は旗の位置の集合を変えないため、配置し直しません。このとき 1 隻目の記録も相手チームへ移すので、1 隻目は入れ替え後も同じ位置のままです。

- 空母の旗には、北極・南極に関わらず、旗の 5m 下(空母の船体の内側、海面より上)に 1 台置きます。
- 陸の旗は、北極(`z > 50000`)のときだけ、旗の 15m 下(地面の下、海面より上)に 1 台置きます。北極より南では固定 IFF があるため置きません。
- 両方の旗が北極にあり、距離 d が 40km 以下のときだけ、2 隻の中点から 2 隻を結ぶ線に垂直な方向へ d/2 ずらした 2 点(高さ 5m)にも置き、ひし形の計 4 台にします。
- d が 40km を超えるときは、1 隻目(相手の旗がまだ無いときに置いた側)の分だけ置きます。2 隻目が後から 40km 以内に入ったら、2 隻目の分と左右 2 台(両方北極のとき)を追加します。
- RED と BLUE の両方が北極にあるときは、北極より南にある固定 IFF を削除します。どちらかの旗が北極より南に戻るか削除されたら、固定 4 地点へ IFF を戻します。戻すのは自動で消した場合だけで、`?mm iff delete`、`?mm iff delete all`、`?mm iff create all` を手動で実行した後は自動では戻しません。旗用 IFF が想定外に消えたときは、次の tick で置き直します。
- 旗用 IFF は `g_savedata.iff_dynamic_vehicles` で固定 IFF と別に管理します。
- 定数は `script.lua` の `g_iff_north_z`、`g_iff_pair_max_distance`、`g_iff_carrier_depth`、`g_iff_land_depth`、`g_iff_min_y`、`g_iff_side_y` です。

試合開始時とスクリプト初期化時に RED、BLUE、PINK 用のランダム周波数を生成します。YLW は 4 番目の標準チームのため、現行 IFF 配信対象外です。

- 登録済み生存車両の `mm_iff_freq` キーパッドへ自チーム周波数を書き込みます。
- IFF 送信機の `mm_iff_freq_1`～`mm_iff_freq_3` へ各チーム周波数を書き込みます。
- RED / BLUE / PINK それぞれ最大 10 台の X・高度・Z を、各チーム 20 個の数値スロットへ 2 float/台で配信します。
- 座標は -128,000～128,000 にクランプして 18 bit ずつ格納します。
- プレイヤー名は小文字化し、`0-9`、`a-z`、`_` だけを最大 10 文字送ります。その他の文字は除外します。VIP は `vip_` 接頭辞で送信するため、名前部分は最大 6 文字です。
- 周波数は変更時に加え、600 tick ごとにプレイヤー車両へ再送します。

### WebMap 連携

初期化時にアドオン名を小文字化して `webmap` と一致するアドオンを探します。見つからなくても Matchmaker 本体は動作します。

見つかった場合は次を連携します。

- 登録車両のチーム色: RED、BLUE、PINK、YLW/Standby
- 車両ごとの最大 HP
- 試合全体の 1 tick 最大ダメージ
- SJAC / SGAC の開始・勝敗終了イベント
- SJAC / SGAC 切り替え時の ground mode
- 自分がスポーンした車両と `order` 済み車両の復元キャッシュ
- RED / BLUE / CENTER の旗車両 ID と CENTER 半径による戦闘エリア同期

WebMap 車両キャッシュは SteamID64 単位です。登録車両が Matchmaker 側に見つからない状態で `?mm order` を実行すると、同じスクリプトセッション中に登録成功したキャッシュだけを使い、正面 8 m・上方 2 mへ復元要求を送ります。Lua 再読み込み前の Bridge 側キャッシュは意図的に使用しません。復元車両は最大 600 tick、ロード完了と親車両の登録を再試行します。

単に車両へ座って紐付けただけでは WebMap キャッシュへ登録されません。

WebMap からの応答は、サーバーコマンド `?event webmap_cache_register`、`?event webmap_cache_restore`、`?event webmap_cache_restore_failed` として受け取ります。登録成功で車両名を確定し、復元成功で車両を再登録し、復元失敗でそのプレイヤーのキャッシュを破棄します。WebMap アドオンが発行するもので、プレイヤーが手で実行するコマンドではありません。

WebMap の `finish_SJAC` / `finish_SGAC` は生存チーム判定による勝利・引き分け時だけ送信します。時間切れ、Admin による中止、参加者 0 件による中断の経路では送信しません。

#### 戦闘エリア同期

`?wm battle_area` へ、RED / BLUE / CENTER の旗車両 ID と CENTER の半径、空母区画の車両 ID を JSON で送信します。座標は含めず、存在しない旗は `null` とします。`radius_m` は CENTER のみに含め、現在半径を整数へ丸めた値です。`hidden_vehicle_ids` は全空母区画の車両 ID、`carrier_teams` はそのチーム別内訳（RED / BLUE / PINK / YELLOW。YLW と Standby は YELLOW）です。チームのない手動空母は `hidden_vehicle_ids` にだけ含みます。

```text
?wm battle_area {"RED":{"vehicle_id":1},"BLUE":{"vehicle_id":2},"CENTER":{"vehicle_id":3,"radius_m":1500},"hidden_vehicle_ids":[11,12,13],"carrier_teams":{"RED":[11,12,13],"BLUE":[],"PINK":[],"YELLOW":[]}}
```

旗の配置・交換・削除、試合開始・終了時に同期します。試合中、RED / BLUE 両方の旗を配置して表示状態を保持している間、または空母が存在する間は、60 tick ごとに強制再送します。待機中や Pause 中も、この条件を満たす場合は再送します。試合終了・中止時は定期再送を停止し、その時点の旗情報を送信します。

送信は 1 tick 遅延させ、送信待ちの古い `battle_area` は最新の 1 件へ置き換えます。通常送信では同じ内容の再送を抑制し、強制再送では同じ内容でも送信します。

### 変更可能な設定

`?mm set [設定名] [値]` で変更します。boolean は小文字の `true` / `false` だけを受け付けます。表の既定値は新規データで使う値で、アドオンプロパティまたは保存済み `g_savedata` により異なる場合があります。

#### 車両・ダメージ

| 設定名 | 型・範囲 | 既定値 | 実際の効果 |
| --- | --- | ---: | --- |
| `vehicle_hp` | integer, 1以上 | 50 | 固定最大 HP。Adaptive HP 時は上限。 |
| `vip_hp_multiplier` | number, 0.1以上 | 1 | VIP の登録車両だけに適用する最大 HP 倍率。`?mm set vip_hp_m <倍率>` を短縮名として使用可能。 |
| `adaptive_hp` | boolean | `false` | ボクセル数連動 HP を有効化。 |
| `min_hp` | integer, 1以上 | 2000 | Adaptive HP の下限。 |
| `hp_per_voxel` | number, 0以上 | 4 | 1 ボクセルあたりの推定 HP。 |
| `hp_step` | integer, 0以上 | 500 | 推定 HP の切り捨て単位。0 なら切り捨てなし。 |
| `max_damage` | integer, 0以上 | 1000 | 1 tick に HP へ反映する最大ダメージ。 |
| `carrier_hp` | integer, 1以上 | 30000 | 空母（CVN-78）の最大 HP。ダメージを 60 倍で計算するため、通知値の合計 500 で撃沈する場合は 30000。出現時・試合終了時・試合開始時にこの値へ戻る。 |
| `sunk_depth` | integer, 0以上 | 1 | Y `< -sunk_depth` を撃破扱い。0 で無効。 |
| `gc_vehicle` | boolean | `true` | 撃破車両グループを 60 tick 後に自動削除。 |
| `auto_link_on_spawn` | boolean | `true` | 自分がスポーンした親車両をロード後に自動登録。コードには旧キー `auto_sit_on_spawn` の移行分岐がありますが、現行順序では先に新キーが既定値補完されるため、通常は旧値で上書きされません。 |

#### 弾薬

| 設定名 | 型・範囲 | 既定値 | 実際の効果 |
| --- | --- | ---: | --- |
| `ammo_supply` | boolean | `true` | ボタンによる弾薬補給を有効化。 |
| `ammo_mg` | integer, -1以上 | -1 | Machine Gun の車両別補給回数。 |
| `ammo_la` | integer, -1以上 | -1 | Light Auto Cannon の車両別補給回数。 |
| `ammo_ra` | integer, -1以上 | -1 | Rotary Auto Cannon の車両別補給回数。 |
| `ammo_ha` | integer, -1以上 | -1 | Heavy Auto Cannon の車両別補給回数。 |
| `ammo_bs` | integer, -1以上 | -1 | Battle Cannon の車両別補給回数。 |
| `ammo_as` | integer, -1以上 | -1 | Artillery Cannon の車両別補給回数。 |

#### 試合・表示

| 設定名 | 型・範囲 | 既定値 | 実際の効果 |
| --- | --- | ---: | --- |
| `game_time` | number, 1以上 | 15 | 試合時間（分）。 |
| `order_enabled` | boolean | `true` | 非 Pause の試合中に `order` を許可。試合前と Pause 中は値に関係なく許可。 |
| `tps_enabled` | boolean | `true` | 試合中のキャラクター・車両三人称視点。 |
| `nameplate_enabled` | boolean | `true` | 試合中のネームプレート。残り 5 分で強制的に true。 |
| `player_status` | integer, 0～1 | 0 | 0=通常の詳細表示、1=チーム別の名前・HPコンパクト表示。変更時にステータス UI を更新。 |
| `player_damage` | boolean | `false` | 試合中のプレイヤーダメージ。 |
| `show_friends` | boolean | `true` | Matchmaker 独自の味方・終盤全車両マップ表示。 |
| `auto_standby` | boolean | `true` | 試合終了時に全保持プレイヤーを生存・Wait へ戻す。 |
| `auto_battle` | boolean | `false` | 通常終了後に 30 秒後シャッフル・基地割当、さらに 10 秒後テレポートを予約。 |
| `damage_popup` | boolean | `true` | ダメージ値・残 HP 率の車両ポップアップを有効化。味方名・距離表示自体は別処理。 |
| `min_damage_popup` | integer, 0以上 | 30 | ダメージを表示する最小蓄積値。 |
| `damage_popup_max_height` | integer, 0以上 | 15 | 遠距離時の車両ポップアップ高さ。 |
| `damage_popup_distance` | integer, 0以上 | 4500 | 車両ポップアップ表示距離。 |

#### 権限・モード

| 設定名 | 型・範囲 | 既定値 | 実際の効果 |
| --- | --- | ---: | --- |
| `auto_auth` | boolean | `true` | プレイヤー参加時に Auth を自動付与。 |
| `auto_admin` | boolean | `false` | SteamID64 `76561198925749199`、`76561198024666675`、`76561197994178477` に限り、参加時に Admin を自動付与。 |
| `game_mode_sjac` | boolean | `true` | SJAC 分岐なら true、SGAC 分岐なら false。`set` では関連プリセットを変更しない。 |
| `battle_mode` | integer, 0～1 | 0 | 0=通常、1=CENTER 縮小戦域。`set` で変更した場合に CENTER 旗を更新。 |

### 現行実装上の注意

- IFF 管理コマンドは全員実行可能です。
- `join` / `leave` は試合中も実行可能です。
- `clear_supply` は待機中に補給と旗を削除します。カウントダウン中と試合中は補給だけを削除します。
- RED / BLUE 旗の削除・再配置は、そのチームの連動空母も削除します。手動の `?mm carrier` 空母は別に管理します。
- `pause` は制限時間だけを止めます。ダメージ、車両 GC、UI、境界砲撃などは継続します。
- `show_friends` という名前ですが、未参加閲覧者と残り 5 分以下の参加者には敵も表示します。
- HP・弾薬設定の通常の `set` は登録済み車両へ遡及しません。
- `auto_battle` は次戦を自動開始せず、チーム分け・基地割当・テレポートまでです。
- `finishGame()` は毎回 `?cleanup`、`leave()` は `?iff_force_leave [peer_id]` をサーバーコマンドとして発行します。これらの受信側がない場合でも本スクリプトは呼び出しを行います。

### アドオン連携仕様

#### 必須アドオンコンポーネントタグ

| タグ | 用途 |
| --- | --- |
| `name=supply` | 補給オブジェクト |
| `name=flag` | 汎用旗 |
| `name=flag_red` | RED 旗 |
| `name=flag_blue` | BLUE 旗 |
| `name=flag_center` | CENTER 旗 |
| `name=iff_sender` | IFF 送信機 |
| `name=alt` | 地表高度チェッカー。`alt` 名のダイヤルが必要 |

#### プレイヤー車両インターフェース

- Keypad `mm_iff_freq`: RED / BLUE / PINK の自チーム IFF 周波数
- 弾薬補給: 「弾薬補給」節に記載したボタン名
- 任意ボタン `?mm ready` / `?mm die`: Ready / 死亡操作
- 車両登録には少なくとも 1 個の座席が必要

#### IFF 送信機インターフェース

- Keypad `mm_iff_freq_1`～`mm_iff_freq_3`: RED / BLUE / PINK 周波数
- 数値 Keypad `1`～`20`: RED の最大 10 台分
- 数値 Keypad `101`～`120`: BLUE の最大 10 台分
- 数値 Keypad `201`～`220`: PINK の最大 10 台分
- 1 台につき奇数側が X と Z 上位、偶数側が Z 下位・高度・名前トークンを含む独自 30 bit float エンコード

### 実装対応索引

README の各仕様は、主に次の [`script.lua`](./script.lua) の定義・関数へ対応します。仕様を変更するときは、該当コードと本文を同時に更新してください。

| README の対象 | `script.lua` の対応箇所 |
| --- | --- |
| コマンド名・権限・引数 | `g_commands`、`g_command_aliases`、`onCustomCommand`、`checkAuth`、`validateArgs` |
| 変更可能設定・既定値 | `g_settings`、`g_default_savedata`、`set` コマンド処理 |
| チーム参加・Ready・死亡・ログアウト | `join`、`leave`、`ready`、`wait`、`kill`、`logoutPlayer`、`resumeLoggedOutPlayer` |
| カウントダウン・開始・終了・勝敗 | `startCountdown`、`stopCountdown`、`startGame`、`finishGame`、`checkFinish` |
| 車両登録・HP・ダメージ・撃破 | `registerVehicle`、`getVehicleMaxHp`、`updateVehicle`、`onVehicleDamaged`、`unregisterVehicle` |
| UI・マップ・Ready 催促 | `updateTeamStatus`、`updatePlayerStatus`、`updatePlayerMapObject`、`updateReadyReminderPopups` |
| SJAC / SGAC | `setGameMode`、`enableSJAC`、`enableSGAC`、`setSettingsToBattle`、`setSettingsToStandby` |
| CENTER 縮小戦域 | `updateCenterFlag`、`getFlagMapRadius`、`updateCenterInfoPopups`、`updateBoundaryWarningPopups`、`updateCenterBoundaryExplosions` |
| 航空・地上基地と旗 | `airports`、`ground_base`、`assignAirbases`、`assignGroundBase`、`spawnFlagAtAdjustedAltitude`、`spawnFlagAt`、`swapFlagPositions` |
| 補給・弾薬 | `g_ammo_supply_buttons`、`g_item_supply_buttons`、`onButtonPress`、`spawnSupply` |
| IFF | `g_iff_spawn_positions`、`generateIffFreqs`、`createIffSender`、`updateIffLayout`、`encodeCoords`、`buildNameTokens`、`onTick` 内 IFF 更新 |
| WebMap | `requestWebMapVehicleCache`、`requestWebMapVehicleRestore`、`handleWebMapCacheEvent`、`bindVehicleTeamToWebMap`、`getWebMapBattleAreaPayload`、`sendWebMapBattleArea` |
| 自動バトル | `scheduleAutoBattle`、`processAutoBattle` |
| 空母・旗連動・空母 HP | `g_aircraft_carrier_parts`、`spawnAircraftCarrier`、`deleteAircraftCarrier`、`requestTeamFlagPlacement`、`spawnCarrierFlag`、`updateAircraftCarrierHp`、`addAircraftCarrierDamage`、`classifyCarrierDamage`、`isAircraftCarrierDestroyed`、`updateCarrierMissileCleanup` |
| CIWS | `g_carrier_ciws_mounts`、`ciwsUpdateCarrierDefence`、`ciwsAssignCarrierTargets`、`ciwsCarrierEligibility`、`ciwsCarrierAircraftShot`、`updateCiwsTargetLink` |

### 空母連動のローカルテスト

戦闘エリア同期の回帰試験は本リポジトリで `node scripts/test_battle_area.js` を実行します。

空母・CIWSの検証は移転先の SJAC_AirCareer で `python scripts/check_carrier.py` を実行します（VS Code 拡張 `actboy168.lua-debug` 1.61.0 同梱の Lua 5.3 を使用）。実際の `script.lua` を読み込み、Stormworks API の代替を使って、海判定・RED / BLUE の独立管理・削除と再配置・入れ替え・失敗時の後片付け・CENTER 除外などを検証します。ゲーム内の描画・衝突・艦橋との相対位置は、このテストの対象外です。

### ライセンス

本リポジトリは [`LICENSE`](./LICENSE) のとおり、The Unlicense によりパブリックドメインへ提供されています。

### 空母の開発資料

空母の設計資料・モデル生成元・検証履歴は、別プロジェクト [SJAC_AirCareer](https://github.com/sk7z-xyz/SJAC_AirCareer) へ移動しました。空母の車両13/14/15と同梱アセット、MODの正本も同プロジェクトの `runtime-assets/` へ移しました。本リポジトリの車両13/14/15は SJAC_AirCareer の `python scripts/deploy_carrier.py` で配備されるコピーです。制御Luaを埋め込んだ `script.lua` と `playlist.xml` は本リポジトリが正本です。

CIWSの元ソース・車両原本・解析資料も [SJAC_AirCareer](https://github.com/sk7z-xyz/SJAC_AirCareer) へ移動しました。ゲーム実行用の埋込み済み `script.lua` は本リポジトリに残しています。

SJAC_AirCareer は非公開リポジトリです。

`playlist.xml` のロケーション `CIWS Validation` と `vehicle_16.xml`、`vehicle_17.xml` は検証用です。環境スポーンせず、`script.lua` からも参照しません。

CIWS単体検証用コマンドと `carrier_status` は検証終了に伴い廃止しました。空母の自動迎撃と `?mm carrier_ciws on|off [RED|BLUE|MANUAL]` は継続します。スポーン後の詳細診断の自動表示も廃止し、ロード完了通知だけを表示します。

空母・CIWSの互換用起動スクリプトと過去の調査用スクリプトは本プロジェクトから撤去しました。生成・検証は `SJAC_AirCareer/scripts/` の正本を直接実行してください。本プロジェクトの `scripts/test_battle_area.js` はBattleMatchmaker本体の戦闘エリア回帰試験です。
