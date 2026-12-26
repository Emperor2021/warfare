/*
	 * Name: CTI_AC_REFRESH_LOADOUT_ON_MOUNTED
	 *
	 * Purpose: Refreshses the weapon mount points on a vehicle
	 * 
	 * Input: _vehicle => Vehicle to refresh mount point
	 *        
	 * Return: <NONE>
	 *
	 * Side effects: <NONE>
	 *
*/
	
_vehicle = _this;

// Grab vehicle loadout choices
_loadout_selections = _vehicle getVariable "CTI_AC_AIRCRAFT_LOADOUT_MOUNTED";
if (isNil "_loadout_selections" || { !(_loadout_selections isEqualType []) }) exitWith {};

// Determine vehicle type
_typeOfValue = typeOf _vehicle;

// Grab the weapon configurations available for this vehicle
_gun_configs = missionNamespace getVariable [ format [ "CTI_LOADOUT_%1_MNT_OPTIONS" , _typeOfValue ] , nil ];
if (isNil "_gun_configs" || { !(_gun_configs isEqualType []) }) exitWith {};

//Loadout chosen index
_loadout_index = _loadout_selections select 0;
if (_loadout_index < 0 || { _loadout_index >= (count _gun_configs) }) exitWith {};

// Mountpoint options for chosen loadout
_all_mountpoint_options = _gun_configs select _loadout_index;
if (isNil "_all_mountpoint_options" || { !(_all_mountpoint_options isEqualType []) }) exitWith {};

// Loop through each mount point
for [ {_mount_index = 0},{ _mount_index < ( count ( _all_mountpoint_options ))},{ _mount_index = _mount_index + 1}] do 
{
	
	//Get options for mountpoint
	_a_mountpoint_options = _all_mountpoint_options select _mount_index;
	
	// Extract chosen mountpoint options
	_mount_loadout = _loadout_selections select ( _mount_index + 1 );
	
	if ( CTI_DEBUG ) then {
		systemChat format [ "_mount_loadout  %1" , _mount_loadout ];
	};
	
	_mount_loadout_weapon_index = _mount_loadout select 0;
	_mount_loadout_magazine_index = _mount_loadout select 1;
	_mount_loadout_enabled  = _mount_loadout select 2;
	
	//Get chosen weapon and magazine classnames 
	_weapon_classname = _a_mountpoint_options select _mount_loadout_weapon_index;
	_magazine_options = ( _a_mountpoint_options select ( _mount_loadout_weapon_index + 1 ) ) select ( _mount_loadout_magazine_index );
	_magazine_classname = _magazine_options select 0;
	_magazine_cost = _magazine_options select 1;
	_turret_position = if (count _magazine_options > 2) then { _magazine_options select 2 } else { [-1] };
		
	if ( CTI_DEBUG ) then {
		systemChat format [ "_magazine_options  %1" , _magazine_options ];
		systemChat format [ "count ( _magazine_options )  %1" , (count ( _magazine_options )) ];
	};
	
	// Проверка: это пилоновый магазин?
	private _isPylon = (getText (configFile >> "CfgMagazines" >> _magazine_classname >> "pylonWeapon")) != "";
	
	if (_isPylon) then {
		// Пилоновый монтаж через setPylonLoadout
		private _pylonIdx = _mount_index + 1;
		if (local _vehicle) then {
			if (_mount_loadout_enabled) then {
				_vehicle setPylonLoadout [_pylonIdx, _magazine_classname, false, _turret_position];
			} else {
				_vehicle setPylonLoadout [_pylonIdx, "", false, _turret_position];
			};
		} else {
			// Если борт не локален, делегируем владельцу через существующий NetSend
			_unit_in_turret = _vehicle turretUnit _turret_position;
			if (!isNull _unit_in_turret) then {
				[["CLIENT", leader _unit_in_turret], "Client_RefreshLoadoutOnAVehicle", [_vehicle]] call CTI_CO_FNC_NetSend;
			};
		};
	} else {
		// Легаси монтаж (пушки, ЛЦУ, тепловые ловушки)
		if (_vehicle turretLocal _turret_position) then {
			private _already_mounted = (_weapon_classname in (_vehicle weaponsTurret _turret_position));
			if (!_already_mounted) then {
				_vehicle addWeaponTurret [_weapon_classname, _turret_position];
			};
			_vehicle addMagazineTurret [_magazine_classname, _turret_position];
			if (!_mount_loadout_enabled) then {
				_vehicle setAmmo [_weapon_classname, 0];
				_vehicle removeWeaponTurret [_weapon_classname, _turret_position];
			};
		} else {
			_unit_in_turret = _vehicle turretUnit _turret_position;
			[["CLIENT", leader _unit_in_turret], "Client_RefreshLoadoutOnAVehicle", [_vehicle]] call CTI_CO_FNC_NetSend;
		};
	};

}; 

// Чистка мусорных пилоновых оружий, которые setPylonLoadout не удаляет автоматически
// ОБЯЗАТЕЛЬНО ПОСЛЕ цикла, когда все пилоны смонтированы
if (local _vehicle) then {
	private _usedPylonWeapons = (getAllPylonsInfo _vehicle) apply { getText (configFile >> "CfgMagazines" >> (_x select 3) >> "pylonWeapon") };
	private _allCompatPylonWeapons = [];
	{
		{
			private _pw = getText (configFile >> "CfgMagazines" >> _x >> "pylonWeapon");
			if (_pw != "" && {!(_pw in _allCompatPylonWeapons)}) then { _allCompatPylonWeapons pushBack _pw; };
		} forEach (_vehicle getCompatiblePylonMagazines (_x select 0));
	} forEach (getAllPylonsInfo _vehicle);

	private _currentWeapons = (_vehicle weaponsTurret [-1]) + (_vehicle weaponsTurret [0]);
	private _leftoverWeapons = _currentWeapons select { _x in _allCompatPylonWeapons && {!(_x in _usedPylonWeapons)} };
	
	{
		if (_x in (_vehicle weaponsTurret [-1])) then { _vehicle removeWeaponTurret [_x, [-1]]; };
		if (_x in (_vehicle weaponsTurret [0])) then { _vehicle removeWeaponTurret [_x, [0]]; };
	} forEach _leftoverWeapons;
};
	
// Force flush of flares ... magic

_vehicle addWeaponTurret [ "FakeHorn" , [-1] ];
_vehicle removeWeaponTurret [ "FakeHorn" , [-1] ];