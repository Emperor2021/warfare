CTI_UI_Purchase_SetIcons = {
	private ["_IDCs", "_index", "_selected"];
	_index = _this;

	// 110008 — иконка города (Town). Была в конфиге, но отсутствовала в массиве,
	// из-за чего при CTI_FACTORY_TOWN = 7 select выходил за границы и _selected оставался неопределённым.
	_IDCs = [110001, 110002, 110003, 110004, 110005, 110006, 110007, 110008];

	// Защита от неверного индекса: подсвечивать нечего — выходим на верхнем уровне функции.
	if !(_index isEqualType 0) exitWith {};
	if (_index < 0 || {_index >= count _IDCs}) exitWith {};

	_selected = _IDCs select _index;
	_IDCS = _IDCS - [_selected];

	{
		((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl _x) ctrlSetTextColor [0.4, 0.4, 0.4, 1];
	} forEach _IDCs;
	((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl _selected) ctrlSetTextColor [0.258823529, 0.713725490, 1, 1];
};

//--- Get the best factory (the closest).
CTI_UI_Purchase_GetFirstAvailableFactories = {
	_fetched = objNull;
	_index = -1;
	_type = "";

	_structures = (CTI_P_SideJoined) call CTI_CO_FNC_GetSideStructures;
	_towns = (CTI_P_SideJoined) call CTI_CO_FNC_GetSideTowns;
	_factories = [CTI_BARRACKS, CTI_LIGHT, CTI_HEAVY, CTI_AIR, CTI_REPAIR, CTI_AMMO, CTI_NAVAL];
	_availables = [];
	{_availables = _availables + ([_x, _structures, player, CTI_BASE_PURCHASE_UNITS_RANGE_EFFECTIVE] call CTI_CO_FNC_GetSideStructuresByType)} forEach _factories;
	_availables = _availables + ([CTI_FTOWN, _towns, player, CTI_TOWNS_CAPTURE_RANGE] call CTI_CO_FNC_GetSideStructuresByType);

	if (count _availables > 0) then {
		_fetched = [player, _availables] call CTI_CO_FNC_GetClosestEntity;
		_nearAction = uiNamespace getVariable "cti_dialog_ui_purchasemenu_action";
		if !(isNil '_nearAction') then { //--- Override by closest?
			if (alive _nearAction && _nearAction in _structures) then {
				_fetched = _nearAction;
			};
		};
		_var = _fetched getVariable "cti_structure_type";
		if (isNil '_var') exitWith {_fetched = objNull};
		_var = missionNamespace getVariable [format ["CTI_%1_%2", CTI_P_SideJoined, _var],[[""]]];
		if (_fetched in CTI_TOWNS) then {_var=[[CTI_FTOWN]]};
		_type = (_var select 0) select 0;
		_index = switch (_type) do {
			case CTI_BARRACKS: {CTI_FACTORY_BARRACKS};
			case CTI_LIGHT: {CTI_FACTORY_LIGHT};
			case CTI_HEAVY: {CTI_FACTORY_HEAVY};
			case CTI_AIR: {CTI_FACTORY_AIR};
			case CTI_REPAIR: {CTI_FACTORY_REPAIR};
			case CTI_AMMO: {CTI_FACTORY_AMMO};
			case CTI_NAVAL: {CTI_FACTORY_NAVAL};
			case CTI_FTOWN: {CTI_FACTORY_TOWN};
			default {-1};
		};
	};

	[_fetched, _index, _type];
};

CTI_UI_Purchase_FillUnitsList = {
	private ["_type", "_var"];
	_type = _this;

	lnbClear ((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 111007);

	_upgrade = switch (_type) do {
		case CTI_BARRACKS: {CTI_UPGRADE_BARRACKS};
		case CTI_LIGHT: {CTI_UPGRADE_LIGHT};
		case CTI_HEAVY: {CTI_UPGRADE_HEAVY};
		case CTI_AIR: {CTI_UPGRADE_AIR};
		default {-1};
	};
	_upgrades = (CTI_P_SideJoined) call CTI_CO_FNC_GetSideUpgrades;

	{
		_var = missionNamespace getVariable _x;

		if !(isNil '_var') then {
			//--- Upgradeable?
			_load = true;
			if (_upgrade > -1) then {
				if (_upgrades select (_var select 5) < _var select CTI_UNIT_UPGRADE) then {_load = false};
			};

			if (_load) then {
				_cost=_var select CTI_UNIT_PRICE;
				// SVB: в режиме обороны цена ×2 на любой вкладке
				if (_type == CTI_FTOWN || {uiNamespace getVariable ["svb_purchase_defense_mode", false]}) then {_cost=_cost*CTI_TOWNS_SHOPS};
				_row = ((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 111007) lnbAddRow [format ["$%1",_cost] , _var select CTI_UNIT_LABEL];
				((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 111007) lnbSetData [[_row, 0], _x];
				((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 111007) lnbSetPicture [[_row, 0], _var select CTI_UNIT_PICTURE];
				((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 111007) lnbSetPictureColor [[_row, 0],[1,1,1,1]];
			};
		};
	} forEach (missionNamespace getVariable format ["CTI_%1_%2Units", CTI_P_SideJoined, _type]);
};

CTI_UI_Purchase_CenterMap = {
	private ["_delay", "_position", "_zoom"];
	_position = _this select 0;
	_delay = _this select 1;
	_zoom = _this select 2;

	ctrlMapAnimClear ((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 110010);
	((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 110010) ctrlMapAnimAdd [_delay, _zoom, _position];
	ctrlMapAnimCommit ((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 110010);
};

CTI_UI_Purchase_UpdateVehicleIcons = {
	private ["_classname", "_IDCs", "_showArray", "_turrets", "_var"];
	_classname = _this;

	_IDCs = [110100, 110101, 110102, 110103];

	if (_classname isKindOf "Man"||
		_classname isKindOf "AAA_System_01_base_F" ||
		_classname isKindOf "SAM_System_01_base_F" ||
        _classname isKindOf "SAM_System_02_base_F" ||
		_classname isKindOf "SAM_System_03_base_F" ||
		_classname isKindOf "SAM_System_04_base_F" ||
		_classname isKindOf "B_Ship_Gun_01_base_F" ||		
		_classname isKindOf "B_Ship_MRLS_01_base_F" ||		
		_classname isKindOf "Radar_System_01_base_F" ||
		_classname isKindOf "Radar_System_02_base_F" ||		
		_classname isKindOf "UAV_01_base_F" ||
		_classname isKindOf "UAV_03_base_F" ||
        _classname isKindOf "UAV_06_base_F" ||
        _classname isKindOf "C_IDAP_UAV_06_F" ||
        _classname isKindOf "UAV_06_antimine_base_F" ||
        _classname isKindOf "B_UGV_02_Demining_F" ||
        _classname isKindOf "B_UGV_02_Science_F" ||
		_classname == "Land_Device_slingloadable_F" ||
		_classname isKindOf "UGV_01_base_F"||
		_classname isKindOf "UAV"||
		_classname isKindOf "StaticWeapon" ||
		_classname isKindOf "Thing"||
		(leader group player)!= player ) then {
		// {
		// ((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl _x) ctrlShow false;
		// } forEach (_IDCs + [110104]);
		call CTI_UI_Purchase_HideVehicleIcons;
	} else {
		_var = missionNamespace getVariable _classname;
		_turrets = _var select CTI_UNIT_TURRETS;

		_showArray = [true, false, false, false];
		{
			if (count _x == 1) then {_showArray set [3, true]};
			if (count _x == 2) then {
				switch (_x select 1) do { case "Gunner": {_showArray set [1, true]}; case "Commander": {_showArray set [2, true]}; };
			};
		} forEach _turrets;

		for '_i' from 0 to (count _IDCs)-1 do {
			((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl (_IDCs select _i)) ctrlShow (_showArray select _i);  //--- Lock
		};

		((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 110104) ctrlShow true;  //--- Lock
		
		if (_classname isKindOf "Tank" || _classname isKindOf "Wheeled_APC_F") then {              // Shield           
		_upgrad = (CTI_P_SideJoined) call CTI_CO_FNC_GetSideUpgrades;
	    _upgrade_level = _upgrad select CTI_UPGRADE_IRS; 	

		   if (_upgrade_level==2) then {
		   ((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 110105) ctrlShow true;  
		   } else { ((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 110105) ctrlShow false;  };
		} else {
		   ((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 110105) ctrlShow false;  
		};
	};

	(_classname) call CTI_UI_Purchase_UpdateCost;
};

CTI_UI_Purchase_UpdateCost = {
	_classname = _this;

	_cost = 0;

	if (_classname != "") then {
		_var = missionNamespace getVariable _classname;
		_cost = _var select 2;		
		_shield_cost = round (_cost / 100) * 20;
		if !(_classname isKindOf "Man") then { //--- Add the vehicle crew cost if applicable
			_crew = switch (true) do { case (_classname isKindOf "Tank"): {"Crew"}; case (_classname isKindOf "Air"): {"Pilot"}; default {"Soldier"}};
			_crew = missionNamespace getVariable format["CTI_%1_%2", CTI_P_SideJoined, _crew];

			//--- Ultimately if we're dealing with a sub we may want to use divers unless that our current soldiers are free-diving champions
			if (_req_classname isKindOf "Ship") then {
				if (getText(configFile >> "CfgVehicles" >> _req_classname >> "simulation") == "submarinex") then { _crew = missionNamespace getVariable format["CTI_%1_Diver", CTI_P_SideJoined] };
			};

			_var_crew_classname = missionNamespace getVariable _crew;
			_veh_infos = call CTI_UI_Purchase_GetVehicleInfo;
			
			if !(isNil '_var_crew_classname') then {
				
				for '_i' from 0 to 2 do { if (_veh_infos select _i) then { _cost = _cost + (_var_crew_classname select 2) } };

				if (_veh_infos select 3) then { //--- Turrets
					{ if (count _x == 1) then { _cost = _cost + (_var_crew_classname select 2) } } forEach (_var select CTI_UNIT_TURRETS);
				};

			};

				if (_veh_infos select 5) then { //--- Shield
				 if (_classname isKindOf "Tank" || _classname isKindOf "Wheeled_APC_F") then { 
					_cost = _cost + _shield_cost;
				 };
				};			
		};
	};
	// SVB: в режиме обороны цена ×2 на любой вкладке
	if (((uiNamespace getVariable "cti_dialog_ui_purchasemenu_factory") getVariable "cti_structure_type") == CTI_FTOWN || {uiNamespace getVariable ["svb_purchase_defense_mode", false]}) then {_cost=_cost*CTI_TOWNS_SHOPS};
	uiNamespace setVariable ["cti_dialog_ui_purchasemenu_unitcost", _cost];
	((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 110014) ctrlSetStructuredText (parseText format["<t align='left'>Cost: <t color='#F56363'>$%1</t></t>", _cost]);
};

CTI_UI_Purchase_HideVehicleIcons = {
	private ["_IDCs"];
	_IDCs = [110100, 110101, 110102, 110103, 110104, 110105];
	{ ((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl _x) ctrlShow false } forEach _IDCs;
};

CTI_UI_Purchase_OnUnitListLoad = {
	private ["_classname"];
	if (lnbCurSelRow 111007 > -1) then {
		_classname = ((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 111007) lnbData [lnbCurSelRow 111007, 0];
		if (_classname != "") then {
			(_classname) call CTI_UI_Purchase_UpdateVehicleIcons;
		} else {
			call CTI_UI_Purchase_HideVehicleIcons;
			("") call CTI_UI_Purchase_UpdateCost;
		};
	} else {
		call CTI_UI_Purchase_HideVehicleIcons;
		("") call CTI_UI_Purchase_UpdateCost;
	};
};

CTI_UI_Purchase_LoadFactories = {
	private ["_closest", "_fetched", "_structures", "_structure_text", "_type", "_var", "_towns"];
	_type = _this;

	_structures = (CTI_P_SideJoined) call CTI_CO_FNC_GetSideStructures;
	_towns= (CTI_P_SideJoined) call CTI_CO_FNC_GetSideTowns;
	if (_type != CTI_FTOWN ) then{
		_fetched = [_type, _structures, player, CTI_BASE_PURCHASE_UNITS_RANGE_EFFECTIVE] call CTI_CO_FNC_GetSideStructuresByType;
	}else {
		_fetched = [_type, _towns, player, CTI_TOWNS_CAPTURE_RANGE] call CTI_CO_FNC_GetSideStructuresByType;
	};
	_var = missionNamespace getVariable [format ["CTI_%1_%2", CTI_P_SideJoined, _type],[[0,"Town"]]];
	_structure_text = (_var select 0) select 1;

	lbClear ((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 110009);

	{
		_closest = _x call CTI_CO_FNC_GetClosestTown;
		((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 110009) lbAdd format ["%1 - %2 (%3m)", _structure_text, _closest getVariable "cti_town_name", round(_closest distance _x)];
	} forEach _fetched;

	uiNamespace setVariable ["cti_dialog_ui_purchasemenu_factory", _fetched select 0];
	uiNamespace setVariable ["cti_dialog_ui_purchasemenu_factory_type", _type];
	uiNamespace setVariable ["cti_dialog_ui_purchasemenu_factories", _fetched];

	if (count _fetched > 0) then {
		[_fetched select 0, 2, .175] call CTI_UI_Purchase_CenterMap;
		((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 110009) lbSetCurSel 0;
	};
};

CTI_UI_Purchase_SetVehicleIconsColor = {
	private ["_color", "_idc"];
	_idc = 110100;
	{
		_color = if (uiNamespace getVariable format ["cti_dialog_ui_purchasemenu_vehicon_%1", _x]) then {[0.258823529, 0.713725490, 1, 1]} else {[0.2, 0.2, 0.2, 1]};

		((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl (_idc + _forEachIndex)) ctrlSetTextColor _color;
	} forEach ['driver','gunner','commander','turrets'];

	_color = if (uiNamespace getVariable "cti_dialog_ui_purchasemenu_vehicon_lock") then {[1, 0.22745098, 0.22745098, 1]} else {[0.2, 0.2, 0.2, 1]};
	((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 110104) ctrlSetTextColor _color;

    _color = if (uiNamespace getVariable "cti_dialog_ui_purchasemenu_vehicon_shield") then {[0, 0.8, 0, 1]} else {[0.2, 0.2, 0.2, 1]};	
	((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl 110105) ctrlSetTextColor _color;
};

CTI_UI_Purchase_GetVehicleInfo = {
	private ["_idc", "_returned", "_selected"];
	_idc = 110100;
	_returned = [false, false, false, false, false, false];

	{
	 _selected = uiNamespace getVariable format ["cti_dialog_ui_purchasemenu_vehicon_%1", _x];
	 if (_selected && ctrlShown ((uiNamespace getVariable "cti_dialog_ui_purchasemenu") displayCtrl (_idc + _forEachIndex))) then {_returned set [_forEachIndex, true]};
	} forEach ['driver','gunner','commander','turrets'];

	if (uiNamespace getVariable "cti_dialog_ui_purchasemenu_vehicon_lock") then {_returned set [4, true]};
	
	_upgrad = (CTI_P_SideJoined) call CTI_CO_FNC_GetSideUpgrades;
	_upgrade_level = _upgrad select CTI_UPGRADE_IRS; 	
	if (_upgrade_level==2) then {
	 if (uiNamespace getVariable "cti_dialog_ui_purchasemenu_vehicon_shield") then {_returned set [5, true]};
        } else {
    if (uiNamespace getVariable "cti_dialog_ui_purchasemenu_vehicon_shield") then {_returned set [5, false]};
		};

	_returned
};
//--- SVB: рендер купленной обороны города в список 110013. Город берём из отдельной переменной.
CTI_UI_Purchase_FillDefenseList = {
	private ["_class", "_data", "_disp", "_label", "_lb", "_mult", "_price", "_row", "_town", "_towns", "_units"];
	_disp = uiNamespace getVariable ["cti_dialog_ui_purchasemenu", displayNull];
	if (isNull _disp) exitWith {};

	_town = uiNamespace getVariable ["svb_purchase_defense_town", objNull];
	_towns = missionNamespace getVariable ["CTI_Towns", []];
	_lb = _disp displayCtrl 110013;
	lbClear _lb;
	if (isNull _town || {!(_town in _towns)}) exitWith {};

	_units = _town getVariable ["svb_town_defense_units", []];
	_mult = missionNamespace getVariable ["CTI_TOWNS_SHOPS", 2];

	{
		_class = _x;
		_data = missionNamespace getVariable _class;
		if (!isNil "_data" && {_data isEqualType []}) then {
			_label = _data param [CTI_UNIT_LABEL, ""];
			if (_label isEqualTo "") then { _label = getText (configFile >> "CfgVehicles" >> _class >> "displayName") };
			if (_label isEqualTo "") then { _label = _class };
			_price = round ((_data param [CTI_UNIT_PRICE, 0]) * _mult);
			_row = _lb lbAdd format ["%1 — $%2", _label, _price];
			_lb lbSetData [_row, _class];
		};
	} forEach _units;
};

//--- SVB: вкл/выкл режима обороны. Работает на ЛЮБОЙ вкладке.
CTI_UI_Purchase_ApplyDefenseMode = {
	private ["_btn", "_disp", "_hide", "_on", "_pos", "_lb", "_bg", "_dtown", "_towns", "_best", "_d"];
	_disp = uiNamespace getVariable ["cti_dialog_ui_purchasemenu", displayNull];
	if (isNull _disp) exitWith {};

	_on = uiNamespace getVariable ["svb_purchase_defense_mode", false];
	// Прячем: команда, размер группы, утилизатор, IN USE, карта, комбо завода
	_hide = [110018, 110902, 100016, 110901, 110010, 110009];
	{ (_disp displayCtrl _x) ctrlShow (!_on); } forEach _hide;

	// Label "Команда :" и "Завод :" без IDC — ловим по позиции из дампа
	{
		_pos = ctrlPosition _x;
		if (ctrlIDC _x < 0 && {abs ((_pos select 0) - 0.515) < 0.01} && {abs ((_pos select 1) - 0.1) < 0.01}) exitWith { _x ctrlShow (!_on); };
	} forEach (allControls _disp);
	{
		_pos = ctrlPosition _x;
		if (ctrlIDC _x < 0 && {abs ((_pos select 0) - 0.515) < 0.01} && {abs ((_pos select 1) - 0.173) < 0.01}) exitWith { _x ctrlShow (!_on); };
	} forEach (allControls _disp);

	// Две пустые подложки справа (y=0.247) прячем в режиме обороны
	{
		_pos = ctrlPosition _x;
		if (ctrlIDC _x < 0 && {abs ((_pos select 0) - 0.515) < 0.01} && {abs ((_pos select 1) - 0.247) < 0.005} && {abs ((_pos select 2) - 0.386) < 0.01}) then {
			if (abs ((_pos select 3) - 0.055) < 0.01 || {abs ((_pos select 3) - 0.273) < 0.01}) then { _x ctrlShow (!_on); };
		};
	} forEach (allControls _disp);

	// Список 110013 + его подложка: растягиваем / возвращаем
	_lb = _disp displayCtrl 110013;
	_bg = controlNull;
	{
		_pos = ctrlPosition _x;
		if (ctrlIDC _x < 0 && {abs ((_pos select 0) - 0.515) < 0.01} && {abs ((_pos select 1) - 0.524) < 0.01} && {abs ((_pos select 3) - 0.251) < 0.01}) exitWith { _bg = _x };
	} forEach (allControls _disp);

	_btn = _disp displayCtrl 100012;
	if (_on) then {
		// Город обороны фиксируем ОДИН РАЗ при входе: ближайший свой в радиусе захвата
		_dtown = uiNamespace getVariable ["svb_purchase_defense_town", objNull];
		if (isNull _dtown) then {
			_towns = missionNamespace getVariable ["CTI_Towns", []];
			_best = 1e9;
			{
				if (!isNull _x && {(_x getVariable ["cti_town_sideID", -1]) isEqualTo CTI_P_SideID}) then {
					_d = player distance _x;
					if (_d < _best) then { _best = _d; _dtown = _x };
				};
			} forEach _towns;
			uiNamespace setVariable ["svb_purchase_defense_town", _dtown];
		};
		_btn ctrlSetText format ["Убрать из обороны: %1", if (!isNull _dtown) then { _dtown getVariable ["cti_town_name", "?"] } else { "-" }];
		_lb ctrlSetPosition [0.515, 0.247, 0.386, 0.526];
		if (!isNull _bg) then { _bg ctrlSetPosition [0.515, 0.247, 0.386, 0.526]; _bg ctrlCommit 0 };
		_lb ctrlCommit 0;
		call CTI_UI_Purchase_FillDefenseList;
	} else {
		_btn ctrlSetText (localize "STR_Menu_Control_CancelQueu");
		_lb ctrlSetPosition [0.515, 0.524, 0.386, 0.251];
		if (!isNull _bg) then { _bg ctrlSetPosition [0.515, 0.524, 0.386, 0.251]; _bg ctrlCommit 0 };
		_lb ctrlCommit 0;
		lbClear _lb;
	};
};