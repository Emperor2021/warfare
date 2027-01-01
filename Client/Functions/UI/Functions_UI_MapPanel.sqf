/*
	Script: Client\Functions\UI\Functions_UI_MapPanel.sqf
	Alias: svb_fnc_mapPanel_*, svb_fnc_mapHUD_refresh, svb_fnc_moneyText
	Description: панель управления на основной карте (display 12): левая колонка разделов
	             + HUD-плашка 899990 (захват сверху по центру, тикер под ним, отряд справа).
	Locality: client (hasInterface). Установка: compile из Init_Client.sqf, Map EH идемпотентен.
	Примечание: название системы (полоса 899980) убрано в Client\FSM\update_actions.fsm, здесь не рисуется.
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

// снос прошлой установки (повторный init / respawn)
private _old = missionNamespace getVariable ["svb_mapPanel_state", objNull];
if (_old isEqualType createHashMap) then {
	{ if (!isNull _x) then { ctrlDelete _x } } forEach (_old getOrDefault ["refs", []]);
	private _e = _old getOrDefault ["ehMap", -1];
	if (_e >= 0) then { removeMissionEventHandler ["Map", _e] };
	// тумблер слоя HUD живёт на главном дисплее - снимаем, иначе после respawn будет дубль
	private _eL = _old getOrDefault ["ehLayer", -1];
	private _d46 = findDisplay 46;
	if (_eL >= 0 && {!isNull _d46}) then { _d46 displayRemoveEventHandler ["KeyDown", _eL] };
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
	// счётчик IDC возвращаем в начало: все контролы панели удалены, номера свободны.
	// иначе за длинную сессию счётчик доползёт до IDC HUD-плашки и перезапишет её.
	_mm set ["idc", 890000];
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

// заголовок раздела: белый + жёсткая чёрная тень, читается на белом и чёрном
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
// ВАЖНО: exitWith внутри forEach прерывает ВЕСЬ цикл (ловушка scope) - только if/else
svb_fnc_mapPanel_list = {
	params ["_titleKey","_items","_back"];
	private _mm = svb_mapPanel_state;
	[] call svb_fnc_mapPanel_clear;
	private _h = _mm get "h"; private _gap = _mm get "gap";
	// считаем реальные кнопки (без разделителей) для расчёта высоты
	private _realItems = _items select { !((_x select 0) isEqualTo "__separator__") };
	private _n = count _realItems;
	private _hasBack = !(isNil "_back" || {_back isEqualTo {}});
	private _hasHeader = (_titleKey != "");
	private _btns = _n + (if (_hasBack) then {1} else {0});
	private _contentH = _btns*_h + (_btns-1)*_gap + (if (_hasBack) then {_mm get "backExtra"} else {0});
	// добавляем увеличенные отступы за каждый разделитель
	private _sepCount = { (_x select 0) isEqualTo "__separator__" } count _items;
	_contentH = _contentH + _sepCount * (_gap * 2);
	private _totalH = (if (_hasHeader) then {(_mm get "headerH")+(_mm get "headerGap")} else {0}) + _contentH;
	private _top = 0.5 - _totalH/2;
	if (_hasHeader) then { [localize _titleKey, _top] call svb_fnc_mapPanel_header; _top = _top + (_mm get "headerH") + (_mm get "headerGap") };
	private _y = _top;
	private _created = [];
	{
		if ((_x select 0) isEqualTo "__separator__") then {
			// разделитель: просто увеличенный отступ, цикл НЕ прерываем
			_y = _y + _gap * 3;
		} else {
			private _labelKey = _x select 0;
			// Net: надпись из состояния сети игрока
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
			_created pushBack _b;
			_y = _y + _h + _gap;
		};
	} forEach _items;
	if (_hasBack) then { [localize "STR_SVB_MapPanel_Back", [_mm get "x", _y+(_mm get "backExtra")-_gap, _mm get "w", _h], _back] call svb_fnc_mapPanel_button };
	["INFO", format ["LIST %1 btn:%2 sep:%3", _titleKey, _n, _sepCount]] call svb_fnc_mapPanel_log;
	_created
};

// иерархия разделов (ключи локализации), действия - существующие диалоги/функции миссии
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
			// как OnThud в радиалке: toggle profileNamespace + save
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
			// как OnEarp в радиалке: toggle soundVolume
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

// корень: раздел 0 только командиру; надписи пунктов вычисляются в list при отрисовке
svb_fnc_mapPanel_root = {
	private _mm = svb_mapPanel_state;
	private _com = call CTI_CL_FNC_IsPlayerCommander;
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

// читаемые деньги: группировка по разрядам, без научной нотации e+6
svb_fnc_moneyText = {
	params [["_value", 0, [0]]];
	private _neg = _value < 0;
	private _n = round (abs _value);
	private _groups = [];
	while {_n >= 1000} do {
		_groups pushBack (_n mod 1000);
		_n = floor (_n / 1000);
	};
	_groups pushBack _n;
	private _out = str (_groups select (count _groups - 1));
	for "_i" from (count _groups - 2) to 0 step -1 do {
		private _gs = str (_groups select _i);
		while {count _gs < 3} do { _gs = "0" + _gs };
		_out = _out + " " + _gs;
	};
	if (_neg) then { _out = "-" + _out };
	_out
};

// HUD-плашка на карте: контрол 899990, слой не ест мышь, тумблер Ctrl+H
svb_fnc_mapHUD_refresh = {
	if (!hasInterface) exitWith {};
	// ранний JIP: данные миссии ещё не поднялись - тихо ждём следующий тик
	if (isNil "CTI_CL_FNC_GetMissionTime" || {isNil "CTI_CO_FNC_GetTownsResources"} || {isNil "CTI_CL_FNC_GetPlayerIncome"} || {isNil "CTI_CL_FNC_GetSkillAI"} || {isNil "CTI_CL_FNC_GetGroupSize"} || {isNil "CTI_Towns"} || {isNil "CTI_P_SideJoined"} || {isNil "CTI_P_SideID"}) exitWith {};
	private _d = findDisplay 12;
	if (isNull _d) exitWith {};

	private _mm = missionNamespace getVariable ["svb_mapPanel_state", createHashMap];
	if !(_mm isEqualType createHashMap) then { _mm = createHashMap };

	private _c = _d displayCtrl 899990;
	if (isNull _c) then { _c = _d ctrlCreate ["RscStructuredText", 899990] };
	if (isNull _c) exitWith { ["ERROR", "HUD: ctrlCreate failed"] call svb_fnc_mapPanel_log };
	// enabled статик перехватывает мышь над картой - отключаем, иначе не поставить маркер
	if (ctrlEnabled _c) then { _c ctrlEnable false };

	// тумблер слоя: Ctrl+H, регистрируем один раз, состояние переживает закрытие карты
	if ((_mm getOrDefault ["ehLayer", -1]) < 0) then {
		private _d46 = findDisplay 46;
		if (!isNull _d46) then {
			private _eL = _d46 displayAddEventHandler ["KeyDown", {
				params ["_dsp", "_dik", "_shift", "_ctrl", "_alt"];
				private _handled = false;
				if (visibleMap && {_ctrl} && {_dik == 35}) then { // 35 = DIK_H
					private _m = missionNamespace getVariable ["svb_mapPanel_state", createHashMap];
					if (_m isEqualType createHashMap) then {
						private _on = !(_m getOrDefault ["hudLayerOn", true]);
						_m set ["hudLayerOn", _on];
						["INFO", format ["HUD layer:%1", _on]] call svb_fnc_mapPanel_log;
					};
					_handled = true;
				};
				_handled
			}];
			_mm set ["ehLayer", _eL];
			["INFO", format ["HUD: layer toggle Ctrl+H, eh:%1", _eL]] call svb_fnc_mapPanel_log;
		};
	};
	if !(_mm getOrDefault ["hudLayerOn", true]) exitWith { if (ctrlShown _c) then { _c ctrlShow false } };
	if !(ctrlShown _c) then { _c ctrlShow true };

	// GetMissionTime отдаёт то число, то строку с ведущим нулём - парсим напрямую
	private _num = {
		if (_this isEqualType 0) exitWith { _this };
		if (_this isEqualType "") exitWith { parseNumber _this };
		0
	};
	private _time = call CTI_CL_FNC_GetMissionTime;
	private _days = 0; private _hours = 0; private _mins = 0; private _secs = 0;
	if (_time isEqualType [] && {count _time >= 3}) then {
		_days = (_time select 0) call _num;
		_hours = (_time select 1) call _num;
		_mins = (_time select 2) call _num;
		if (count _time >= 4) then { _secs = (_time select 3) call _num };
	};
	private _maxHours = missionNamespace getVariable ["CTI_MAX_MISSION_TIME", 0];
	if !(_maxHours isEqualType 0) then { _maxHours = 0 };
	private _passedSec = _days * 86400 + _hours * 3600 + _mins * 60 + _secs;
	private _leftStr = localize "STR_SVB_MapPanel_HUD_NoLimit";
	private _leftSec = -1;
	if (_maxHours > 0) then {
		_leftSec = (_maxHours * 3600 - _passedSec) max 0;
		private _lh = floor (_leftSec / 3600);
		private _lm = floor ((_leftSec mod 3600) / 60);
		private _ls = floor (_leftSec mod 60);
		_leftStr = format ["%1:%2:%3",
			if (_lh < 10) then {"0" + str _lh} else {str _lh},
			if (_lm < 10) then {"0" + str _lm} else {str _lm},
			if (_ls < 10) then {"0" + str _ls} else {str _ls}];
	};

	// города и доход меняются медленно: считаем раз в 5 секунд (замер: 88 городов ~1 мс)
	private _sideIncome = _mm getOrDefault ["hudSideIncome", -1];
	private _friendlyTowns = _mm getOrDefault ["hudFriendly", -1];
	private _totalValue = _mm getOrDefault ["hudTotalValue", 0];
	private _ourValue = _mm getOrDefault ["hudOurValue", 0];
	if (diag_tickTime - (_mm getOrDefault ["hudCacheT", -100]) >= 5) then {
		// GetSideUpgrades знает только west/east, на civilian/resistance вернёт [] и уронит select
		if (CTI_P_SideJoined in [west, east]) then {
			_sideIncome = (CTI_P_SideJoined) call CTI_CO_FNC_GetTownsResources;
			if !(_sideIncome isEqualType 0) then { _sideIncome = -1 };
		} else {
			_sideIncome = -1;
		};
		private _ft = (CTI_P_SideJoined) call CTI_CO_FNC_GetFriendlyTowns;
		_friendlyTowns = if (_ft isEqualType []) then { count _ft } else { -1 };
		// ценность городов - основной показатель победы (update_victory.fsm:98), города справочно
		_totalValue = 0;
		_ourValue = 0;
		{
			private _val = _x getVariable ["cti_town_value", 0];
			if (_val isEqualType 0) then {
				_totalValue = _totalValue + _val;
				private _sid = _x getVariable ["cti_town_sideID", -1];
				if (_sid isEqualType 0 && {_sid == CTI_P_SideID}) then { _ourValue = _ourValue + _val };
			};
		} forEach CTI_Towns;
		_mm set ["hudSideIncome", _sideIncome];
		_mm set ["hudFriendly", _friendlyTowns];
		_mm set ["hudTotalValue", _totalValue];
		_mm set ["hudOurValue", _ourValue];
		_mm set ["hudCacheT", diag_tickTime];
	};

	// победа в update_victory.fsm: все города (стр.92) ИЛИ ценность строго больше 75% (стр.98)
	private _totalTowns = count (missionNamespace getVariable ["CTI_Towns", []]);
	private _townsLeft = if (_friendlyTowns >= 0) then { (_totalTowns - _friendlyTowns) max 0 } else { -1 };
	private _needValue = floor (_totalValue * 0.75) + 1;
	private _valueLeft = (_needValue - _ourValue) max 0;
	// процент и остаток считаем по ценности: по ней миссия заканчивается раньше, чем по всем городам
	private _pct = if (_totalValue > 0) then { round (_ourValue / _totalValue * 100) } else { 0 };
	private _frText = if (_friendlyTowns >= 0) then { str _friendlyTowns } else { "--" };
	private _won = (_totalTowns > 0 && {_friendlyTowns >= _totalTowns}) || {(_totalValue > 0) && {_ourValue >= _needValue}};
	private _restColor = if (_won) then { "#7CFC00" } else { "#e8bd12" };
	private _restText = if (_totalValue <= 0) then { "--" } else { if (_won) then { localize "STR_SVB_MapPanel_HUD_Victory" } else { str _valueLeft } };
	private _sideIncomeText = if (_sideIncome >= 0) then { [_sideIncome] call svb_fnc_moneyText } else { "--" };

	private _playerIncome = call CTI_CL_FNC_GetPlayerIncome;
	// КШМ: та же формула, что в update_actions.fsm (база x прошедшие часы)
	private _hqBase = missionNamespace getVariable ["CTI_BASE_HQ_REPAIR_PRICE", 0];
	if !(_hqBase isEqualType 0) then { _hqBase = 0 };
	private _hqCost = round (_hqBase * (time / 60 / 60));

	// скилл: тот же источник и округление, что в верхней строке миссии
	private _aiSkill = call CTI_CL_FNC_GetSkillAI;
	if !(_aiSkill isEqualType 0) then { _aiSkill = 0 };
	_aiSkill = (round (_aiSkill * 100)) / 100;

	// отряд: численность из штатной CTI_CL_FNC_GetGroupSize (база параметра + 1 за каждые 100 очков)
	private _squadMax = call CTI_CL_FNC_GetGroupSize;
	if !(_squadMax isEqualType 0) then { _squadMax = 0 };
	private _gsParam = missionNamespace getVariable ["CTI_PLAYERS_GROUPSIZE", 0];
	if !(_gsParam isEqualType 0) then { _gsParam = 0 };
	private _score = if (isNull player) then {0} else {score player};
	if !(_score isEqualType 0) then { _score = 0 };
	private _toNext = 0;
	if (_gsParam > 100) then {
		// следующий порог = (текущий бонус + 1) * 100, остаток считаем от него (score бывает и минусовым)
		_toNext = ceil ((((floor (_score / 100)) + 1) * 100) - _score);
	};
	private _toNextText = if (_gsParam > 100) then { str _toNext } else { "-" };

	private _sideColor = switch (CTI_P_SideJoined) do {
		case east: {"#FF4444"};
		case west: {"#4488FF"};
		default {"#FFFFFF"};
	};
	private _timeColor = if (_leftSec >= 0 && {_leftSec < 3600}) then {"#FF4444"} else {"#e8bd12"};

	// вся вёрстка в ключе локализации: захват и тикер по центру, отряд справа
	private _text = format [
		localize "STR_SVB_MapPanel_HUD",
		_sideColor, _frText, _totalTowns, _pct, _restColor, _restText,
		_timeColor, _leftStr, _maxHours,
		_sideIncomeText, [_playerIncome] call svb_fnc_moneyText, [_hqCost] call svb_fnc_moneyText,
		_aiSkill toFixed 2, _squadMax, _toNextText
	];

	_c ctrlSetPosition [safezoneX + 0.01, safezoneY + 0.006, safezoneW - 0.02, 0.24];
	_c ctrlSetStructuredText parseText _text;
	_c ctrlCommit 0;

	// трассировка раз в минуту, не каждый тик
	if (_secs == 0) then {
		["INFO", format ["HUD towns:%1/%2 left:%3 value:%4/%5 income:%6 skill:%7 size:%8 score:%9 toNext:%10", _friendlyTowns, _totalTowns, _townsLeft, _ourValue, _needValue, _sideIncome, _aiSkill, _squadMax, _score, _toNextText]] call svb_fnc_mapPanel_log;
	};
};

// монитор командования + обновление HUD раз в секунду пока карта открыта
svb_fnc_mapPanel_monitor = {
	private _mm = svb_mapPanel_state;
	private _my = _mm get "runId";
	private _gen = (_mm getOrDefault ["monGen", 0]) + 1;
	_mm set ["monGen", _gen];
	private _last = call CTI_CL_FNC_IsPlayerCommander;
	while {
		visibleMap
		&& !isNil "svb_mapPanel_state"
		&& (svb_mapPanel_state getOrDefault ["runId", -1]) == _my
		&& (svb_mapPanel_state getOrDefault ["monGen", -1]) == _gen
	} do {
		[] call svb_fnc_mapHUD_refresh; // HUD: сразу при открытии карты, дальше 1 Гц
		sleep 1;
		private _com = call CTI_CL_FNC_IsPlayerCommander;
		if (_com != _last) then {
			_last = _com;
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
			[] spawn svb_fnc_mapPanel_monitor; // монитор сам сразу обновит HUD
		};
	};
}];
_mm set ["ehMap", _eh];

if (!isNull findDisplay 12) then {
	[] call svb_fnc_mapPanel_drawCurrent;
	[] spawn svb_fnc_mapPanel_monitor;
};
["INFO", format ["INSTALLED MapEH:%1", _eh]] call svb_fnc_mapPanel_log;