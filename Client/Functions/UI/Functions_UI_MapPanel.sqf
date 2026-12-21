/*
	Script: Client\Functions\UI\Functions_UI_MapPanel.sqf
	Alias: svb_fnc_mapPanel_*
	Description: панель оперативного управления на основной карте (display 12), левая колонка.
	Locality: client (hasInterface). Установка: compile из Init_Client.sqf, Map EH идемпотентен.
	Комментарии по-русски.
*/
if (!hasInterface) exitWith {};

// логгер: INFO только при svb_debug_enabled, ERROR/WARN всегда
svb_fnc_mapPanel_log = {
	params [["_lvl", "INFO", [""]], ["_msg", "", [""]]];
	private _always = _lvl in ["ERROR", "WARN"];
	private _enabled = missionNamespace getVariable ["svb_debug_enabled", false];
	if (!_always && {!_enabled}) exitWith {};
	diag_log text format ["[SVB][MAPPANEL][%1][cli:%2 t:%3] %4", _lvl, clientOwner, diag_tickTime toFixed 3, _msg];
};

// снос остаточного прототипа, если он ещё жив в сессии
if (!isNil "svb_proto_mapmenu") then {
	private _p = svb_proto_mapmenu;
	{ if (!isNull _x) then { ctrlDelete _x } } forEach (_p getOrDefault ["refs", []]);
	private _pe = _p getOrDefault ["ehMap", -1];
	if (_pe >= 0) then { removeMissionEventHandler ["Map", _pe] };
	svb_proto_mapmenu = nil;
};

// снос прошлой установки (повторный init / respawn)
private _old = missionNamespace getVariable ["svb_mapPanel_state", objNull];
if (_old isEqualType createHashMap) then {
	{ if (!isNull _x) then { ctrlDelete _x } } forEach (_old getOrDefault ["refs", []]);
	private _e = _old getOrDefault ["ehMap", -1];
	if (_e >= 0) then { removeMissionEventHandler ["Map", _e] };
};
svb_mapPanel_state = createHashMap;
private _mm = svb_mapPanel_state;
_mm set ["refs", []]; _mm set ["idc", 890000]; _mm set ["runId", diag_tickTime]; _mm set ["view", "root"];

// разметка: экранные доли, перевод через SafeZone (резолюция-независимо)
private _S = 0.7;
_mm set ["S", _S];
_mm set ["x", 0.005];
_mm set ["w", 0.22*_S]; _mm set ["h", 0.045*_S]; _mm set ["gap", 0.008*_S];
_mm set ["headerH", 0.05*_S]; _mm set ["headerGap", 0.01*_S]; _mm set ["backExtra", 0.02*_S];
_mm set ["font", 0.021*_S*1.3];
_mm set ["headerFont", 0.021*_S*1.3];
_mm set ["btnColor", [0.10,0.14,0.18,0.90]]; _mm set ["btnHover", [0.12,0.24,0.36,0.96]];
_mm set ["txtColor", [0.78,0.85,0.90,1.00]]; _mm set ["txtHover", [1,1,1,1]];
_mm set ["bracket", [0.45,0.85,1.00,0.95]]; _mm set ["fontFamily", "PuristaBold"];

svb_fnc_mapPanel_rect = {
	params ["_fx","_fy","_fw","_fh"];
	[safezoneX+_fx*safezoneW, safezoneY+_fy*safezoneH, _fw*safezoneW, _fh*safezoneH]
};

// надпись Net-кнопки = текущее состояние сети игрока
svb_fnc_mapPanel_netLabel = {
	private _on = (player getVariable ["CTI_Net", -1]) != -1;
	localize (if (_on) then {"STR_SVB_MapPanel_NetOn"} else {"STR_SVB_MapPanel_NetOff"})
};

svb_fnc_mapPanel_clear = {
	private _mm = svb_mapPanel_state;
	private _list = _mm getOrDefault ["refs", []];
	_mm set ["refs", []];
	private _n = 0;
	{ if (!isNull _x) then { ctrlDelete _x; _n = _n + 1 } } forEach _list;
	["INFO", format ["CLEAR deleted:%1", _n]] call svb_fnc_mapPanel_log;
};

svb_fnc_mapPanel_gate = {
	params ["_type"];
	private _ok = true; private _r = "";
	private _com = call CTI_CL_FNC_IsPlayerCommander;
	private _cc = CTI_Base_ControlCenterInRange && Client_AN_Connected;
	switch (_type) do {
		case "COM": { _ok = _com; if (!_ok) then { _r = localize "STR_SVB_MapPanel_DenyCom" } };
		case "CC": { _ok = _cc; if (!_ok) then { _r = localize "STR_SVB_MapPanel_DenyCC" } };
		case "CC_COM": { _ok = _com && _cc; if (!_ok) then { _r = localize "STR_SVB_MapPanel_DenyCCCom" } };
		case "AN": { _ok = Client_AN_Connected && !CTI_P_PreBuilding; if (!_ok) then { _r = localize "STR_SVB_MapPanel_DenyAN" } };
		case "ARTY": { _ok = _cc && ((missionNamespace getVariable ["CTI_ARTILLERY_SETUP", -1]) > -1); if (!_ok) then { _r = localize "STR_SVB_MapPanel_DenyArty" } };
		case "SAT": { private _u = (CTI_P_SideJoined) call CTI_CO_FNC_GetSideUpgrades; _ok = _cc && ((_u select CTI_UPGRADE_SATELLITE) > 0); if (!_ok) then { _r = localize "STR_SVB_MapPanel_DenySat" } };
		case "HALO": {
			_ok = (vehicle player == player) && !CTI_P_PreBuilding && CTI_Base_HaloInRange
				&& ([CTI_P_SideJoined, CTI_UPGRADE_HALO, 1] call CTI_CO_FNC_HasUpgrade)
				&& ((missionNamespace getVariable ["CTI_SM_HALO", 0]) == 1)
				&& (time - (missionNamespace getVariable ["CTI_HALO_LASTTIME", -1e9]) >= (missionNamespace getVariable ["CTI_HALO_COOLDOWN", 0]));
			if (!_ok) then { _r = localize "STR_SVB_MapPanel_DenyHalo" };
		};
		case "NUKE": { private _f = [group player, CTI_P_SideJoined] call CTI_CO_FNC_GetFunds; private _c = missionNamespace getVariable ["CTI_NUKE_COST_LAUNCH", 0]; _ok = _com && (_f >= _c); if (!_ok) then { _r = format [localize "STR_SVB_MapPanel_DenyNuke", _c] } };
		case "PRIORITY": { _ok = _com && !CTI_P_PreBuilding && !CTI_P_Repairing; if (!_ok) then { _r = localize "STR_SVB_MapPanel_DenyPriority" } };
		case "DISAC": { private _l = missionNamespace getVariable ["SM_Last_dis", 0]; private _t = missionNamespace getVariable ["SM_TO_dis", 0]; _ok = _com && !CTI_P_PreBuilding && !CTI_P_Repairing && !isNull (CTI_P_SideLogic getVariable ["CTI_PRIORITY", objNull]) && (time > (_l + _t)); if (!_ok) then { _r = localize "STR_SVB_MapPanel_DenyDisac" } };
		case "ANET": { _ok = (missionNamespace getVariable ["CTI_EW_ANET", 0]) == 1; if (!_ok) then { _r = localize "STR_SVB_MapPanel_DenyANET" } };
	};
	[_ok, _r]
};

svb_fnc_mapPanel_open = {
	params ["_gate","_dlg","_labelKey"];
	private _c = [_gate] call svb_fnc_mapPanel_gate;
	if (_c select 0) then {
		["INFO", format ["OPEN %1", _dlg]] call svb_fnc_mapPanel_log;
		openMap false; closeDialog 0; createDialog _dlg;
	} else {
		["INFO", format ["DENY %1 | %2", _dlg, _c select 1]] call svb_fnc_mapPanel_log;
		hint format ["%1: %2", localize _labelKey, _c select 1];
	};
};

svb_fnc_mapPanel_bracket = {
	params ["_d","_fr"];
	private _mm = svb_mapPanel_state; private _S = _mm get "S";
	private _bx = (_fr select 0)+(_fr select 2)+0.004*_S; private _by = _fr select 1; private _bh = _fr select 3;
	private _segs = [[_bx+0.006*_S,_by,0.003*_S,_bh],[_bx,_by,0.010*_S,0.003*_S],[_bx,_by+_bh-0.003*_S,0.010*_S,0.003*_S]];
	private _brs = [];
	{
		private _idc = _mm get "idc"; _mm set ["idc", _idc+1];
		private _s = _d ctrlCreate ["RscText", _idc];
		_s ctrlSetPosition (_x call svb_fnc_mapPanel_rect);
		_s ctrlSetBackgroundColor (_mm get "bracket"); _s ctrlSetFade 1; _s ctrlCommit 0;
		_brs pushBack _s; (_mm get "refs") pushBack _s;
	} forEach _segs;
	_brs
};

svb_fnc_mapPanel_button = {
	params ["_text","_fr","_action",["_anim",0.25]];
	private _mm = svb_mapPanel_state; private _d = findDisplay 12;
	if (isNull _d) exitWith { ["ERROR", "button: display 12 isNull"] call svb_fnc_mapPanel_log; objNull };
	private _pos = _fr call svb_fnc_mapPanel_rect;
	private _idc = _mm get "idc"; _mm set ["idc", _idc+1];
	private _b = _d ctrlCreate ["RscButtonMenu", _idc];
	if (isNull _b) exitWith { objNull };
	(_mm get "refs") pushBack _b;
	_b setVariable ["svb_base_pos", _pos]; _b setVariable ["svb_frac", _fr]; _b setVariable ["svb_action", _action];
	_b ctrlSetPosition [_pos select 0, _pos select 1, _pos select 2, 0.001];
	_b ctrlSetFade 1; _b ctrlSetText _text;
	_b ctrlSetBackgroundColor (_mm get "btnColor"); _b ctrlSetTextColor (_mm get "txtColor");
	_b ctrlSetFont (_mm get "fontFamily"); _b ctrlSetFontHeight ((_mm get "font")*safezoneH);
	_b ctrlCommit 0;
	_b ctrlSetPosition _pos; _b ctrlSetFade 0; _b ctrlCommit _anim;
	_b ctrlAddEventHandler ["MouseEnter", {
		params ["_ctrl"]; private _mm = svb_mapPanel_state; private _d = findDisplay 12;
		if (isNull _d) exitWith {};
		private _brs = _ctrl getVariable ["svb_brackets", []];
		if (count _brs == 0) then { _brs = [_d, _ctrl getVariable "svb_frac"] call svb_fnc_mapPanel_bracket; _ctrl setVariable ["svb_brackets", _brs] };
		{ if (!isNull _x) then { _x ctrlSetFade 0; _x ctrlCommit 0.06 } } forEach _brs;
		_ctrl ctrlSetBackgroundColor (_mm get "btnHover"); _ctrl ctrlSetTextColor (_mm get "txtHover"); _ctrl ctrlCommit 0.08;
	}];
	_b ctrlAddEventHandler ["MouseExit", {
		params ["_ctrl"]; private _mm = svb_mapPanel_state;
		{ if (!isNull _x) then { _x ctrlSetFade 1; _x ctrlCommit 0.12 } } forEach (_ctrl getVariable ["svb_brackets", []]);
		_ctrl ctrlSetBackgroundColor (_mm get "btnColor"); _ctrl ctrlSetTextColor (_mm get "txtColor"); _ctrl ctrlCommit 0.12;
	}];
	_b ctrlAddEventHandler ["ButtonClick", {
		params ["_ctrl"]; private _mm = svb_mapPanel_state; private _S = _mm get "S";
		private _act = _ctrl getVariable ["svb_action", {}]; private _base = _ctrl getVariable ["svb_base_pos", [0,0,0,0]];
		private _px = 0.003*_S*safezoneW; private _py = 0.002*_S*safezoneH;
		_ctrl ctrlSetPosition [(_base select 0)+_px, (_base select 1)+_py, (_base select 2)-2*_px, (_base select 3)-2*_py];
		_ctrl ctrlCommit 0.04;
		[_ctrl, _act, _base] spawn {
			params ["_c","_a","_bp"];
			sleep 0.05;
			if (!isNull _c) then { _c ctrlSetPosition _bp; _c ctrlCommit 0.06 };
			sleep 0.02;
			if (!isNull _c) then { [_c] call _a };
		};
	}];
	_b
};

// заголовок: белый + жёсткая чёрная тень, читается на белом и чёрном
svb_fnc_mapPanel_header = {
	params ["_text","_fy"];
	private _mm = svb_mapPanel_state; private _d = findDisplay 12;
	if (isNull _d) exitWith {};
	private _idc = _mm get "idc"; _mm set ["idc", _idc+1];
	private _hd = _d ctrlCreate ["RscStructuredText", _idc];
	(_mm get "refs") pushBack _hd;
	_hd ctrlSetPosition ([_mm get "x", _fy, _mm get "w", _mm get "headerH"] call svb_fnc_mapPanel_rect);
	_hd ctrlSetFont (_mm get "fontFamily"); _hd ctrlSetFontHeight ((_mm get "headerFont")*safezoneH);
	_hd ctrlSetFade 1;
	_hd ctrlSetStructuredText parseText format ["<t font='%1' size='1' align='center' color='#FFFFFF' shadow='2' shadowColor='#000000'>%2</t>", _mm get "fontFamily", _text];
	_hd ctrlCommit 0; _hd ctrlSetFade 0; _hd ctrlCommit 0.20;
};

// список по центру высоты; titleKey="" => без заголовка; возвращает кнопки пунктов
// маркер "__separator__" = увеличенный зазор перед следующей кнопкой
// ВАЖНО: exitWith внутри forEach прерывает ВЕСЬ цикл (ловушка scope, п.10) - только if/else
svb_fnc_mapPanel_list = {
	params ["_titleKey","_items","_back"];
	private _mm = svb_mapPanel_state;
	[] call svb_fnc_mapPanel_clear;
	private _h = _mm get "h"; private _gap = _mm get "gap";
	private _realItems = _items select { !((_x select 0) isEqualTo "__separator__") };
	private _n = count _realItems;
	private _hasBack = !(isNil "_back" || {_back isEqualTo {}});
	private _hasHeader = (_titleKey != "");
	private _btns = _n + (if (_hasBack) then {1} else {0});
	private _contentH = _btns*_h + (_btns-1)*_gap + (if (_hasBack) then {_mm get "backExtra"} else {0});
	private _sepCount = { (_x select 0) isEqualTo "__separator__" } count _items;
	_contentH = _contentH + _sepCount * (_gap * 2);
	private _totalH = (if (_hasHeader) then {(_mm get "headerH")+(_mm get "headerGap")} else {0}) + _contentH;
	private _top = 0.5 - _totalH/2;
	if (_hasHeader) then { [localize _titleKey, _top] call svb_fnc_mapPanel_header; _top = _top + (_mm get "headerH") + (_mm get "headerGap") };
	private _y = _top;
	private _created = [];
	{
		if ((_x select 0) isEqualTo "__separator__") then {
			_y = _y + _gap * 3;
		} else {
			private _labelKey = _x select 0;
			// Net: надпись из состояния сети
			if (_labelKey in ["STR_SVB_MapPanel_NetOn", "STR_SVB_MapPanel_NetOff"]) then {
				_labelKey = if ((player getVariable ["CTI_Net", -1]) != -1) then {"STR_SVB_MapPanel_NetOn"} else {"STR_SVB_MapPanel_NetOff"};
			};
			// Тактический вид: надпись из profileNamespace
			if (_labelKey in ["STR_SVB_MapPanel_TacticalViewOn", "STR_SVB_MapPanel_TacticalViewOff"]) then {
				_labelKey = if (profileNamespace getVariable ["HUD_Tactical", true]) then {"STR_SVB_MapPanel_TacticalViewOn"} else {"STR_SVB_MapPanel_TacticalViewOff"};
			};
			// Беруши: надпись из soundVolume
			if (_labelKey in ["STR_SVB_MapPanel_EarpPlugsOn", "STR_SVB_MapPanel_EarpPlugsOff"]) then {
				_labelKey = if (soundVolume < 1) then {"STR_SVB_MapPanel_EarpPlugsOn"} else {"STR_SVB_MapPanel_EarpPlugsOff"};
			};
			private _b = [localize _labelKey, [_mm get "x", _y, _mm get "w", _h], _x select 1, 0.16+_forEachIndex*0.03] call svb_fnc_mapPanel_button;
			if (!isNull _b) then { _b setVariable ["svb_label_key", _labelKey] };
			_created pushBack _b;
			_y = _y + _h + _gap;
		};
	} forEach _items;
	if (_hasBack) then { [localize "STR_SVB_MapPanel_Back", [_mm get "x", _y+(_mm get "backExtra")-_gap, _mm get "w", _h], _back] call svb_fnc_mapPanel_button };
	["INFO", format ["LIST %1 btn:%2 sep:%3", _titleKey, _n, _sepCount]] call svb_fnc_mapPanel_log;
	_created
};

// раздел "ШТАБ И СЕРВИС" (индекс 2): Halo выше Net, TacticalView и EarPlugs с динамической надписью
_mm set ["pages", [
	["STR_SVB_MapPanel_SecBase", [
		["STR_SVB_MapPanel_Upgrades", { ["CC","CTI_RscTabletUpgradeMenu","STR_SVB_MapPanel_Upgrades"] call svb_fnc_mapPanel_open }],
		["STR_SVB_MapPanel_Priority", { private _c = ["PRIORITY"] call svb_fnc_mapPanel_gate; if (_c select 0) then { 0 spawn SM_Ask_Priority } else { hint format ["%1: %2", localize "STR_SVB_MapPanel_Priority", _c select 1] } }],
		["STR_SVB_MapPanel_Disactivate", { private _c = ["DISAC"] call svb_fnc_mapPanel_gate; if (_c select 0) then { 0 spawn SM_Disactivate_Town } else { hint format ["%1: %2", localize "STR_SVB_MapPanel_Disactivate", _c select 1] } }],
		["STR_SVB_MapPanel_Workers", { ["COM","CTI_RscTabletWorkersMenu","STR_SVB_MapPanel_Workers"] call svb_fnc_mapPanel_open }],
		["STR_SVB_MapPanel_Nuke", { private _c = ["NUKE"] call svb_fnc_mapPanel_gate; if (_c select 0) then { 0 execVM "Addons\Nuke\Nuke_Client_Action.sqf" } else { hint format ["%1: %2", localize "STR_SVB_MapPanel_Nuke", _c select 1] } }]
	]],
	["STR_SVB_MapPanel_SecForces", [
		["STR_SVB_MapPanel_Service", { ["AN","CTI_RscTabletServiceMenu","STR_SVB_MapPanel_Service"] call svb_fnc_mapPanel_open }],
		["STR_SVB_MapPanel_Arty", { ["ARTY","CTI_RscArtilleryMenu","STR_SVB_MapPanel_Arty"] call svb_fnc_mapPanel_open }],
		["STR_SVB_MapPanel_Sat", { ["SAT","CTI_RscSatelitteCamera","STR_SVB_MapPanel_Sat"] call svb_fnc_mapPanel_open }],
		["STR_SVB_MapPanel_UnitsCam", { ["CC","CTI_RscUnitsCamera","STR_SVB_MapPanel_UnitsCam"] call svb_fnc_mapPanel_open }],
		["STR_SVB_MapPanel_Group", { ["INFO", "OPEN RscDisplayDynamicGroups"] call svb_fnc_mapPanel_log; openMap false; closeDialog 0; createDialog "RscDisplayDynamicGroups" }]
	]],
	["STR_SVB_MapPanel_SecStaff", [
		["STR_SVB_MapPanel_Transfer", { ["AN","CTI_RscTabletTransferResourcesMenu","STR_SVB_MapPanel_Transfer"] call svb_fnc_mapPanel_open }],
		["STR_SVB_MapPanel_Halo", { private _c = ["HALO"] call svb_fnc_mapPanel_gate; if (_c select 0) then { openMap false; 0 execVM "Addons\ATM_airdrop\atm_airdrop.sqf" } else { hint format ["%1: %2", localize "STR_SVB_MapPanel_Halo", _c select 1] } }],
		["STR_SVB_MapPanel_NetOff", {
			private _ctrl = _this select 0;
			private _c = ["ANET"] call svb_fnc_mapPanel_gate;
			if !(_c select 0) exitWith { hint format ["%1: %2", call svb_fnc_mapPanel_netLabel, _c select 1] };
			private _on = (player getVariable ["CTI_Net", -1]) != -1;
			private _v = if (_on) then {-1} else {CTI_P_SideID};
			player setVariable ["CTI_Net", _v, true];
			player setVariable ["AN_NetOff", _on, true];
			player setVariable ["AN_iNet", _v, true];
			if (vehicle player != player) then {
				(vehicle player) setVariable ["CTI_Net", _v, true];
				(vehicle player) setVariable ["AN_iNet", _v, true];
			};
			if (!isNull _ctrl) then { _ctrl ctrlSetText (call svb_fnc_mapPanel_netLabel) };
			["INFO", format ["NET -> %1", _v]] call svb_fnc_mapPanel_log;
			hint (call svb_fnc_mapPanel_netLabel);
		}],
		["STR_SVB_MapPanel_TacticalViewOff", {
			// динамическая надпись: состояние из profileNamespace
			private _ctrl = _this select 0;
			private _cur = profileNamespace getVariable ["HUD_Tactical", true];
			profileNamespace setVariable ["HUD_Tactical", !_cur];
			saveProfileNamespace;
			if (!isNull _ctrl) then {
				_ctrl ctrlSetText (localize (if (!_cur) then {"STR_SVB_MapPanel_TacticalViewOn"} else {"STR_SVB_MapPanel_TacticalViewOff"}));
			};
			["INFO", format ["HUD_Tactical -> %1", !_cur]] call svb_fnc_mapPanel_log;
			hint (if (!_cur) then { localize "STR_SVB_MapPanel_TacticalViewOn" } else { localize "STR_SVB_MapPanel_TacticalViewOff" });
		}],
		["STR_SVB_MapPanel_EarpPlugsOff", {
			// динамическая надпись: состояние из soundVolume
			private _ctrl = _this select 0;
			if (soundVolume < 1) then {
				0.5 fadeSound 1;
				if (!isNull _ctrl) then { _ctrl ctrlSetText (localize "STR_SVB_MapPanel_EarpPlugsOff") };
				hint (localize "STR_SVB_MapPanel_EarpPlugsOff");
			} else {
				0.5 fadeSound 0.25;
				if (!isNull _ctrl) then { _ctrl ctrlSetText (localize "STR_SVB_MapPanel_EarpPlugsOn") };
				hint (localize "STR_SVB_MapPanel_EarpPlugsOn");
			};
			["INFO", format ["soundVolume -> %1", soundVolume]] call svb_fnc_mapPanel_log;
		}],
		["__separator__", nil],
		["STR_SVB_MapPanel_Eject", { openMap false; if (call CTI_CL_FNC_IsPlayerCommander) then { ["SERVER","Server_Com_Leave",CTI_P_SideJoined] call CTI_CO_FNC_NetSend } else { if (CTI_CL_V_TUTORIAL_ENDED) then { ["SERVER","Server_Vote_Eject",[player,CTI_P_SideJoined]] call CTI_CO_FNC_NetSend } else { hint (localize "STR_SVB_MapPanel_DenyVoteTutorial") } } }],
		["STR_SVB_MapPanel_Help", { ["AN","CTI_RscTabletOnlineHelpMenu","STR_SVB_MapPanel_Help"] call svb_fnc_mapPanel_open }],
		["STR_SVB_MapPanel_Video", { ["AN","CTI_RscVideoSettingsMenu_tablet","STR_SVB_MapPanel_Video"] call svb_fnc_mapPanel_open }]
	]],
	["STR_SVB_MapPanel_SecAI", [
		["STR_SVB_MapPanel_MapCmd", { ["CC_COM","CTI_RscMapCommandMenu","STR_SVB_MapPanel_MapCmd"] call svb_fnc_mapPanel_open }],
		["STR_SVB_MapPanel_AIMicro", { ["AN","CTI_RscAIMicromanagementMenu","STR_SVB_MapPanel_AIMicro"] call svb_fnc_mapPanel_open }]
	]]
]];

svb_fnc_mapPanel_showPage = {
	params ["_idx"];
	private _mm = svb_mapPanel_state;
	_mm set ["view", _idx];
	private _p = (_mm get "pages") select _idx;
	[_p select 0, _p select 1, { svb_mapPanel_state set ["view", "root"]; [] call svb_fnc_mapPanel_root }] call svb_fnc_mapPanel_list;
};

// корень: раздел 0 только командиру; надписи пунктов (включая Net) вычисляются в list при отрисовке
svb_fnc_mapPanel_root = {
	private _mm = svb_mapPanel_state;
	private _com = call CTI_CL_FNC_IsPlayerCommander;
	_mm set ["lastCom", _com];
	_mm set ["view", "root"];
	private _items = []; private _idxs = [];
	{
		private _i = _forEachIndex;
		if (_i != 0 || _com) then {
			_items pushBack [_x select 0, { private _c = _this select 0; [_c getVariable ["svb_page_idx", 0]] call svb_fnc_mapPanel_showPage }];
			_idxs pushBack _i;
		};
	} forEach (_mm get "pages");
	private _btns = ["", _items, nil] call svb_fnc_mapPanel_list;
	{ if (!isNull _x) then { _x setVariable ["svb_page_idx", _idxs select _forEachIndex] } } forEach _btns;
	["INFO", format ["ROOT com:%1 sections:%2", _com, count _items]] call svb_fnc_mapPanel_log;
};

svb_fnc_mapPanel_drawCurrent = {
	private _mm = svb_mapPanel_state;
	private _v = _mm getOrDefault ["view", "root"];
	if (_v isEqualType "") then { [] call svb_fnc_mapPanel_root } else { [_v] call svb_fnc_mapPanel_showPage };
};

// монитор командования: одно поколение на запуск, состояние lastCom обновляется, иначе спам перерисовок
svb_fnc_mapPanel_monitor = {
	private _mm = svb_mapPanel_state;
	private _my = _mm get "runId";
	// новый запуск гасит предыдущие мониторы (быстрое закрытие/открытие карты не плодит дубли)
	private _gen = (_mm getOrDefault ["monGen", 0]) + 1;
	_mm set ["monGen", _gen];
	private _last = call CTI_CL_FNC_IsPlayerCommander;
	_mm set ["lastCom", _last];
	while {
		visibleMap
		&& !isNil "svb_mapPanel_state"
		&& (svb_mapPanel_state getOrDefault ["runId", -1]) == _my
		&& (svb_mapPanel_state getOrDefault ["monGen", -1]) == _gen
	} do {
		sleep 1;
		private _com = call CTI_CL_FNC_IsPlayerCommander;
		if (_com != _last) then {
			_last = _com;
			_mm set ["lastCom", _com]; // фиксируем в состоянии, иначе следующий монитор снова увидит устаревшее значение
			private _v = _mm getOrDefault ["view", "root"];
			if (!_com && (_v isEqualType 0) && {_v == 0}) then { _mm set ["view", "root"] };
			["INFO", format ["COM changed -> %1", _com]] call svb_fnc_mapPanel_log;
			[] call svb_fnc_mapPanel_drawCurrent;
		};
	};
};

// Map EH: пересоздание по открытию (display 12 живёт через закрытие, refs не сбрасываем)
private _eh = addMissionEventHandler ["Map", {
	params ["_isOpen"];
	private _mm = missionNamespace getVariable ["svb_mapPanel_state", createHashMap];
	if (count _mm == 0) exitWith {};
	if (_isOpen) then {
		[_mm] spawn {
			params ["_mm"];
			private _t = time + 5;
			waitUntil { sleep 0.02; !isNull findDisplay 12 || time > _t };
			if (isNull findDisplay 12) exitWith { ["ERROR", "map open timeout"] call svb_fnc_mapPanel_log };
			sleep 0.05;
			[] call svb_fnc_mapPanel_drawCurrent;
			[] spawn svb_fnc_mapPanel_monitor;
		};
	};
}];
_mm set ["ehMap", _eh];

if (!isNull findDisplay 12) then {
	[] call svb_fnc_mapPanel_drawCurrent;
	[] spawn svb_fnc_mapPanel_monitor;
};
["INFO", format ["INSTALLED MapEH:%1", _eh]] call svb_fnc_mapPanel_log;