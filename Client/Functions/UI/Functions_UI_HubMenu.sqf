/*
	Script: Client\Functions\UI\Functions_UI_HubMenu.sqf
	Alias: svb_fnc_hub_*
	Description: hub-меню по удержанию ~ (DIK 41) в дисплее CTI_RscInteraction (IDD 510000).
	             Кнопки: стройка (командир), снаряжение, юниты. Отказ - понятный хинт.
	             Второй уровень меню не закрывается по отпусканию ~.
	Locality: client (hasInterface). Установка: compile из Init_Client.sqf, EH KeyDown/KeyUp на display 46.
*/
if (!hasInterface) exitWith {};

// логгер: INFO только при svb_debug_enabled, ERROR/WARN всегда
svb_fnc_hub_log = {
	params [["_lvl", "INFO", [""]], ["_msg", "", [""]]];
	private _always = _lvl in ["ERROR", "WARN"];
	private _enabled = missionNamespace getVariable ["svb_debug_enabled", false];
	if (!_always && {!_enabled}) exitWith {};
	diag_log text format ["[SVB][HUB][%1][cli:%2 t:%3] %4", _lvl, clientOwner, diag_tickTime toFixed 3, _msg];
};

// сколько у стороны построено заводов/фабрик
svb_fnc_hub_factCount = {
	private _types = [CTI_BARRACKS, CTI_LIGHT, CTI_HEAVY, CTI_AIR, CTI_AMMO, CTI_REPAIR, CTI_NAVAL];
	private _n = 0;
	{
		private _cfg = missionNamespace getVariable [format ["CTI_%1_%2", CTI_P_SideJoined, typeOf _x], []];
		if (count _cfg > 0 && {(((_cfg select 0) select 0) in _types)}) then { _n = _n + 1 };
	} forEach ((CTI_P_SideJoined) call CTI_CO_FNC_GetSideStructures);
	_n
};

// пре-чек: ключ локализации отказа или "" если можно.
// Стройка (OnBFact) НЕ зависит от сети - в миссионном обработчике проверки AN нет.
svb_fnc_hub_checkBuy = {
	params ["_hnd"];
	private _deny = "";
	private _needNet = (_hnd != "OnBFact");
	if (_needNet && {!Client_AN_Connected}) exitWith { "STR_SVB_Hub_Deny_NoNet" };
	switch (_hnd) do {
		case "OnUnits": {
			if ((call svb_fnc_hub_factCount) == 0) then {
				_deny = "STR_SVB_Hub_Deny_NoFactories";
			} else {
				private _inRange = CTI_Base_BarracksInRange || CTI_Base_LightInRange || CTI_Base_HeavyInRange ||
					CTI_Base_AirInRange || CTI_Base_AmmoInRange || CTI_Base_RepairInRange ||
					CTI_Base_NavalInRange || CTI_Town_InRange;
				if (!_inRange) then { _deny = "STR_SVB_Hub_Deny_FarFactories" };
			};
		};
		case "OnGear": {
			if (!isNil "CTI_UI_Gear_LoadAvailableUnits") then {
				if (count (call CTI_UI_Gear_LoadAvailableUnits) == 0) then { _deny = "STR_SVB_Hub_Deny_GearNoUnits" };
			};
		};
		case "OnBFact": {
			if (!CTI_Base_HQInRange) then { _deny = "STR_SVB_Hub_Deny_BuildFar" };
		};
	};
	_deny
};

// закрыть безопасно: если открыт второй уровень или чужой диалог (ИЗА и т.д.) - 
// диалоги не трогаем, только кнопки хаба
svb_fnc_hub_hide = {
	private _second =
		(!isNull findDisplay 600000) ||
		(!isNull findDisplay 70000) ||
		(!isNull findDisplay 1000000) ||
		(!isNull findDisplay 200000);
	
	// ЗАЩИТА: если открыт диалог ИЗА (39000) или любой другой CTI-диалог кроме хаба -
	// НЕ вызываем closeDialog 0, иначе убьём чужой диалог.
	// closeDialog 0 закрывает ЛЮБОЙ открытый диалог, а не только 510000.
	private _foreignDialog = 
		(!isNull findDisplay 39000) ||
		(!isNull findDisplay 500000) ||
		(!isNil {uiNamespace getVariable "cti_dialog_ui_aircraftloadoutmenu"}) ||
		(!isNil {uiNamespace getVariable "cti_dialog_ui_tabletmain"}) ||
		(!isNil {uiNamespace getVariable "cti_dialog_ui_gear"}) ||
		(!isNil {uiNamespace getVariable "cti_dialog_ui_purchasemenu"}) ||
		(!isNil {uiNamespace getVariable "cti_dialog_ui_servicemenu"});
	
	missionNamespace setVariable ["svb_hub_open", false];
	private _refs = missionNamespace getVariable ["svb_hub_refs", []];
	missionNamespace setVariable ["svb_hub_refs", []];
	{ if (!isNull _x) then { ctrlDelete _x } } forEach _refs;
	
	if (_second || _foreignDialog) exitWith {
		["INFO", format ["HIDE soft: second:%1 foreign:%2", _second, _foreignDialog]] call svb_fnc_hub_log;
	};
	if (isNull findDisplay 510000) exitWith {};
	closeDialog 0;
	["INFO", "HIDE done"] call svb_fnc_hub_log;
};

// уборка при закрытии дисплея + запоминание курсора.
// getMousePosition отдаёт абсолютные UI-координаты, setMousePosition ждёт 0..1 - переводим.
// ВАЖНО: сброс hub_open ПЕРВЫМ ДЕЛОМ, чтобы watchdog не убил чужой диалог (ИЗА и т.д.)
// уборка при закрытии дисплея + запоминание курсора.
// getMousePosition отдаёт абсолютные UI-координаты, setMousePosition ждёт 0..1 - переводим.
svb_fnc_hub_teardown = {
	private _mp = getMousePosition;
	if (_mp isEqualType [] && {count _mp >= 2}) then {
		private _nx = ((_mp select 0) - safeZoneX) / safeZoneW;
		private _ny = ((_mp select 1) - safeZoneY) / safeZoneH;
		private _ok = (_nx >= 0 && _nx <= 1 && _ny >= 0 && _ny <= 1);
		// Проверка: позиция мыши должна быть в пределах экрана игры, не на рабочем столе
		// При сворачивании игры getMousePosition возвращает координаты рабочего стола
		private _safeMinX = safeZoneX;
		private _safeMaxX = safeZoneX + safeZoneW;
		private _safeMinY = safeZoneY;
		private _safeMaxY = safeZoneY + safeZoneH;
		private _inGameArea = (_mp select 0 >= _safeMinX && _mp select 0 <= _safeMaxX && 
		                      _mp select 1 >= _safeMinY && _mp select 1 <= _safeMaxY);
		if (_ok && _inGameArea) then {
			missionNamespace setVariable ["svb_hub_mouse_saved", [_nx, _ny]];
			["INFO", format ["MOUSE saved raw:%1 norm:%2", _mp, [_nx, _ny]]] call svb_fnc_hub_log;
		} else {
			if (!_inGameArea) then {
				["WARN", format ["MOUSE discard: out of game area raw:%1 norm:[%2,%3]", _mp, _nx, _ny]] call svb_fnc_hub_log;
			} else {
				missionNamespace setVariable ["svb_hub_mouse_saved", nil];
				["WARN", format ["MOUSE discard: invalid coords raw:%1 norm:[%2,%3]", _mp, _nx, _ny]] call svb_fnc_hub_log;
			};
		};
	};
	missionNamespace setVariable ["svb_hub_open", false];
	private _refs = missionNamespace getVariable ["svb_hub_refs", []];
	missionNamespace setVariable ["svb_hub_refs", []];
	{ if (!isNull _x) then { ctrlDelete _x } } forEach _refs;
};

// построение кнопок на дисплее меню (вызывается из onLoad CTI_RscInteraction)
svb_fnc_hub_build = {
	private _d = uiNamespace getVariable ["svb_hub_display", displayNull];
	if (isNull _d) exitWith { ["ERROR", "build: hub display isNull"] call svb_fnc_hub_log };

	// курсор: сохранённая позиция (0..1) или центр
	private _saved = missionNamespace getVariable ["svb_hub_mouse_saved", []];
	private _hasSaved = (count _saved == 2);
	if (_hasSaved) then {
		_hasSaved = ((_saved select 0) >= 0 && (_saved select 0) <= 1 && (_saved select 1) >= 0 && (_saved select 1) <= 1);
	};
	if (_hasSaved) then {
		setMousePosition _saved;
		["INFO", format ["MOUSE restore: %1", _saved]] call svb_fnc_hub_log;
	};

	// чистим прошлые контролы, чтобы не было дублей при повторном onLoad
	private _oldRefs = missionNamespace getVariable ["svb_hub_refs", []];
	{ if (!isNull _x) then { ctrlDelete _x } } forEach _oldRefs;
	for "_i" from 890500 to 890520 do {
		private _c = _d displayCtrl _i;
		if (!isNull _c) then { ctrlDelete _c };
	};

	missionNamespace setVariable ["svb_hub_open", true];
	missionNamespace setVariable ["svb_hub_t0", time];

	private _com = call CTI_CL_FNC_IsPlayerCommander;
	private _items = [];
	if (_com) then { _items pushBack [localize "STR_SVB_Hub_Build", "OnBFact"] };
	_items pushBack [localize "STR_SVB_Hub_Gear", "OnGear"];
	_items pushBack [localize "STR_SVB_Hub_Units", "OnUnits"];

	private _w = 0.60; private _h = 0.10; private _fs = 0.058;
	private _n = count _items;
	private _startY = 0.5 - (_n - 1) * 0.08;
	private _idcB = 890510;
	private _refs = [];

	{
		private _label = _x select 0;
		private _handler = _x select 1;
		private _ty = _startY + _forEachIndex * 0.16;
		private _trect = [0.5 - _w/2, _ty - _h/2, _w, _h];

		private _b = _d ctrlCreate ["RscButton", 890500 + _forEachIndex];
		if (!isNull _b) then {
			_b ctrlSetText _label;
			_b setVariable ["svb_hub_label", _label];
			_b setVariable ["svb_hub_handler", _handler];
			_b ctrlSetFont "PuristaBold";
			_b ctrlSetFontHeight _fs;
			_b ctrlSetBackgroundColor [0.10,0.14,0.18,0.90];
			_b ctrlSetTextColor [0.90,0.95,1.00,1.00];
			_b ctrlSetPosition [0.5 - _w/2, 0.5 - _h/2, _w, _h];
			_b ctrlSetFade 1;
			_b ctrlCommit 0;
			_b setVariable ["svb_hub_target", _trect];

			// скобки ховера по бокам
			private _brs = [];
			{
				private _idc = _idcB;
				_idcB = _idcB + 1;
				private _s = _d ctrlCreate ["RscText", _idc];
				_s ctrlSetPosition _x;
				_s ctrlSetBackgroundColor [0.45,0.85,1.00,0.95];
				_s ctrlSetFade 1;
				_s ctrlCommit 0;
				_brs pushBack _s;
				_refs pushBack _s;
			} forEach [
				[(_trect select 0) - 0.008, _trect select 1, 0.004, _h],
				[(_trect select 0) + _w + 0.004, _trect select 1, 0.004, _h]
			];
			_b setVariable ["svb_hub_br", _brs];

			_b ctrlAddEventHandler ["MouseEnter", {
				params ["_ctrl"];
				_ctrl ctrlSetBackgroundColor [0.16,0.28,0.42,0.95];
				_ctrl ctrlSetTextColor [1,1,1,1];
				_ctrl ctrlCommit 0.06;
				{ if (!isNull _x) then { _x ctrlSetFade 0; _x ctrlCommit 0.06 } } forEach (_ctrl getVariable ["svb_hub_br", []]);
			}];

			_b ctrlAddEventHandler ["MouseExit", {
				params ["_ctrl"];
				_ctrl ctrlSetBackgroundColor [0.10,0.14,0.18,0.90];
				_ctrl ctrlSetTextColor [0.90,0.95,1.00,1.00];
				_ctrl ctrlCommit 0.12;
				{ if (!isNull _x) then { _x ctrlSetFade 1; _x ctrlCommit 0.12 } } forEach (_ctrl getVariable ["svb_hub_br", []]);
			}];

			_b ctrlAddEventHandler ["ButtonClick", {
				params ["_ctrl"];
				private _hnd = _ctrl getVariable ["svb_hub_handler", ""];
				private _lbl = _ctrl getVariable ["svb_hub_label", ""];
				private _deny = [_hnd] call svb_fnc_hub_checkBuy;
				if (_deny != "") exitWith {
					["WARN", format ["DENY: %1 -> %2", _lbl, _deny]] call svb_fnc_hub_log;
					hint (localize _deny);
				};
				["INFO", format ["CLICK: %1 -> %2", _lbl, _hnd]] call svb_fnc_hub_log;
				// флаг перехода глушит автоповтор миссионного KeyHandler (case 41)
				missionNamespace setVariable ["svb_hub_transition", true];
				call svb_fnc_hub_hide;
				if (!isNil "TABLET_GET_TARGET") then { uiNamespace setVariable ["INT_TARG", call TABLET_GET_TARGET] };
				[_hnd] spawn {
					params ["_h"];
					sleep 0.05;
					[_h] call compile preprocessFileLineNumbers "Addons\Strat_mode\Tablet\Events_UI_Interact.sqf";
					private _t = time + 0.8;
					waitUntil {
						sleep 0.05;
						(!isNull findDisplay 600000) || (!isNull findDisplay 70000) || (!isNull findDisplay 1000000) || (!isNull findDisplay 200000) || (time > _t)
					};
					missionNamespace setVariable ["svb_hub_transition", false];
				};
			}];

			_refs pushBack _b;
		};
	} forEach _items;

	missionNamespace setVariable ["svb_hub_refs", _refs];

	// вылет из центра
	{
		private _t = _x getVariable ["svb_hub_target", []];
		if (count _t == 4) then {
			_x ctrlSetPosition _t;
			_x ctrlSetFade 0;
			_x ctrlCommit 0.25;
		};
	} forEach _refs;

	// watchdog: таймаут только при потерянном keyup (held=false), иначе автоповтор открывает хаб заново
	[] spawn {
		waitUntil {
			sleep 0.4;
			private _open = missionNamespace getVariable ["svb_hub_open", false];
			if (typeName _open != "BOOL") then { _open = false };
			private _held = missionNamespace getVariable ["svb_hub_held", false];
			if (typeName _held != "BOOL") then { _held = false };
			private _t0 = missionNamespace getVariable ["svb_hub_t0", 0];
			(!_open) || (visibleMap) || (!isNull findDisplay 49) || (!alive player) || (!_held && (time - _t0 > 15))
		};
		if (missionNamespace getVariable ["svb_hub_open", false]) then {
			call svb_fnc_hub_hide;
		};
	};

	["INFO", format ["SHOW com:%1 btn:%2", _com, _n]] call svb_fnc_hub_log;
};

svb_fnc_hub_keydown = {
	params ["_disp", "_dik"];
	if (_dik != 41) exitWith { false };
	if (missionNamespace getVariable ["svb_hub_held", false]) exitWith { true };
	missionNamespace setVariable ["svb_hub_held", true];
	if (missionNamespace getVariable ["svb_hub_open", false]) exitWith { call svb_fnc_hub_hide; true };
	if ((!isNull findDisplay 600000)||(!isNull findDisplay 70000)||(!isNull findDisplay 1000000)||(!isNull findDisplay 200000)) exitWith { true };
	if (!isNil "TABLET_GET_TARGET") then { uiNamespace setVariable ["INT_TARG", call TABLET_GET_TARGET] };
	createDialog "CTI_RscInteraction";
	true
};

svb_fnc_hub_keyup = {
	params ["_disp", "_dik"];
	if (_dik != 41) exitWith { false };
	missionNamespace setVariable ["svb_hub_held", false];
	// Отпустили клавишу — закрыть меню
	call svb_fnc_hub_hide;
	true
};

svb_fnc_hub_install = {
	if (!hasInterface) exitWith {};
	private _d = findDisplay 46;
	if (isNull _d) exitWith { ["ERROR", "install: display 46 isNull"] call svb_fnc_hub_log };

	private _old = missionNamespace getVariable ["svb_hub_eh", []];
	if (count _old == 2) then {
		_d displayRemoveEventHandler ["KeyDown", _old select 0];
		_d displayRemoveEventHandler ["KeyUp", _old select 1];
	};

	for "_i" from 890500 to 890520 do {
		private _c = _d displayCtrl _i;
		if (!isNull _c) then { ctrlDelete _c };
	};

	missionNamespace setVariable ["svb_hub_open", false];
	missionNamespace setVariable ["svb_hub_held", false];
	missionNamespace setVariable ["svb_hub_transition", false];
	missionNamespace setVariable ["svb_hub_refs", []];

	private _idDown = _d displayAddEventHandler ["KeyDown", { _this call svb_fnc_hub_keydown }];
	private _idUp = _d displayAddEventHandler ["KeyUp", { _this call svb_fnc_hub_keyup }];
	missionNamespace setVariable ["svb_hub_eh", [_idDown, _idUp]];
	["INFO", format ["INSTALLED eh:%1", [_idDown, _idUp]]] call svb_fnc_hub_log;
};

// display 46 на старте init может быть ещё null - ждём в spawn
0 spawn {
	waitUntil { sleep 0.1; !isNull findDisplay 46 };
	call svb_fnc_hub_install;
};