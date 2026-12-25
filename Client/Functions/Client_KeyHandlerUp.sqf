
/*
	Original File: fn_keyHandler.sqf
	Author: Bryan "Tonic" Boardwine

	File: Client_KeyHandlerUp.sqf
	Author: 1911

	Description:
	Main key handler for event 'keyUp'
*/

private ["_alt","_code","_ctrl","_ctrlKey","_dir","_return","_shift"];

_ctrl = _this select 0;
_code = _this select 1;
_shift = _this select 2;
_ctrlKey = _this select 3;
_alt = _this select 4;

_return = false;

if ( _code in ([(profilenamespace getvariable ['CTI_TABLET_KEY',41])] + (actionKeys "User5")) ) then {_code = 41};

switch (_code) do {

};

_return
