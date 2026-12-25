private ["_action","_groups","_sideLetter"];
_action = _this select 0;

switch (_action) do {
	case "onLoad": {
		_groups = (CTI_P_SideJoined) call CTI_CO_FNC_GetSideGroups;

		_track = player;
		showCinemaBorder false;

		// _ep = _track weaponDirection currentWeapon _track;
		// _pitch = (_ep) call CTI_UI_UnitsCamera_GetPitchFromDirectionVector;
		_pitch = 0;
		_dir = 180;
		_distance = 2.5;
		_pos = [(sin _dir)*(cos _pitch * _distance),(cos _pitch) * (cos _dir * _distance),1.5-(sin _pitch * _distance)];

		CTI_UnitsCamera = "camera" camCreate getPos _track;
		CTI_UnitsCamera camSetTarget _track;
		CTI_UnitsCamera camSetRelPos _pos;
		CTI_UnitsCamera camCommit 0;

		if (difficultyOption "thirdPersonView" == 1) then {
			uiNamespace setVariable ["cti_dialog_ui_unitscam_camview", "external"];
			CTI_UnitsCamera cameraEffect ["EXTERNAL", "BACK"];
			vehicle _track switchCamera "EXTERNAL";

			((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180021) ctrlSetPosition [SafeZoneX + (SafeZoneW * 0.01), SafeZoneY + (SafeZoneH * 0.80), SafeZoneW * 0.14, SafeZoneH * 0.04]; ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180021) ctrlCommit 0; //--- Bring back the button!
		} else {
			uiNamespace setVariable ["cti_dialog_ui_unitscam_camview", "internal"];
			vehicle _track switchCamera "INTERNAL";
		};

		uiNamespace setVariable ["cti_dialog_ui_unitscam_anchor", nil];
		uiNamespace setVariable ["cti_dialog_ui_unitscam_camview_in", cameraView];
		uiNamespace setVariable ["cti_dialog_ui_unitscam_screenselect", objNull];
		uiNamespace setVariable ["cti_dialog_ui_unitscam_pitch", 0];
		uiNamespace setVariable ["cti_dialog_ui_unitscam_dir", 180];
		uiNamespace setVariable ["cti_dialog_ui_unitscam_focus", _track];

		((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180001) ctrlAddEventHandler ["MouseButtonDown", "nullReturn = _this call CTI_UI_KeyHandler_UnitsCam_MouseButtonDown"];
		((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180001) ctrlAddEventHandler ["MouseButtonUp", "nullReturn = _this call CTI_UI_KeyHandler_UnitsCam_MouseButtonUp"];
		// ((uiNamespace getVariable "cti_dialog_ui_satcam") displayCtrl 170001) ctrlAddEventHandler ["MouseZChanged", "nullReturn = _this call CTI_UI_KeyHandler_SatelitteCamera_MouseZChanged"];
		((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180001) ctrlAddEventHandler ["MouseMoving", "nullReturn = _this call CTI_UI_KeyHandler_UnitsCam_MouseMoving"];
		((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180001) ctrlAddEventHandler ["MouseHolding", "nullReturn = _this call CTI_UI_KeyHandler_UnitsCam_MouseMoving"];

		ctrlSetFocus ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180001);

		_groups = (CTI_P_SideJoined) call CTI_CO_FNC_GetSideGroups;
		uiNamespace setVariable ["cti_dialog_ui_unitscam_groups", _groups];
		_origin = uiNamespace getVariable "cti_dialog_ui_unitscam_origin";
		if (isNil '_origin') then { _origin = objNull };
		{
			((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180100) lbAdd format ["%1 (%2)",groupID _x, if (isPlayer leader _x) then {name leader _x} else {"AI"}];
			if (isNull _origin) then {
				if (group _track == _x) then {((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180100) lbSetCurSel _forEachIndex};
			} else {
				if (group _origin == _x) then {if (_origin == leader _x) then {uiNamespace setVariable ["cti_dialog_ui_unitscam_origin", nil]}; ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180100) lbSetCurSel _forEachIndex};
			};
		} forEach _groups;

		if (isNil {uiNamespace getVariable "cti_dialog_ui_unitscam_showgroups"}) then {uiNamespace setVariable ["cti_dialog_ui_unitscam_showgroups", true]};
		if (uiNamespace getVariable "cti_dialog_ui_unitscam_showgroups") then {
			((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180007) ctrlSetText "Hide Teams";
		} else {
			((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180007) ctrlSetText "Show Teams";
			{((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl _x) ctrlShow false} forEach [180002, 180003, 180004, 180005, 180006, 180100, 180101];
		};

		if (isNil {uiNamespace getVariable "cti_dialog_ui_unitscam_showmap"}) then {uiNamespace setVariable ["cti_dialog_ui_unitscam_showmap", true]};
		if (uiNamespace getVariable "cti_dialog_ui_unitscam_showmap") then {
			((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180008) ctrlSetText "Hide Map";
		} else {
			((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180008) ctrlSetText "Show Map";
			{((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl _x) ctrlShow false} forEach [180009, 180010];
		};

		if (isNil {uiNamespace getVariable "cti_dialog_ui_unitscam_showinfo"}) then {uiNamespace setVariable ["cti_dialog_ui_unitscam_showinfo", false]};
		if (uiNamespace getVariable "cti_dialog_ui_unitscam_showinfo") then {
			((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180015) ctrlSetText "Hide Info";
		} else {
			((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180015) ctrlSetText "Show Info";
			{((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl _x) ctrlShow false} forEach [180016, 180018];
		};

		//--- Render in. Where the bloody hell is the dialog option to render thing invisible at first? visible = 0 ?!?!
		{((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl _x) ctrlSetPosition [SafeZoneX + (SafeZoneW * 0.01), SafeZoneY + (SafezoneH * 0.06), SafeZoneW * 0.31, SafeZoneH * 0.6]; ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl _x) ctrlCommit 0} forEach [180016, 180018];
		((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180009) ctrlSetPosition [SafeZoneX + (SafeZoneW * 0.8), SafeZoneY + (SafezoneH * 0.62), SafeZoneW * 0.19, SafeZoneH * 0.32]; ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180009) ctrlCommit 0;
		((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180010) ctrlSetPosition [SafeZoneX + (SafeZoneW * 0.805), SafeZoneY + (SafezoneH * 0.63), SafeZoneW * 0.18, SafeZoneH * 0.30]; ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180010) ctrlCommit 0;
		((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180002) ctrlSetPosition [SafeZoneX + (SafeZoneW * 0.8), SafeZoneY + (SafezoneH * 0.06), SafeZoneW * 0.19, SafeZoneH * 0.55]; ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180002) ctrlCommit 0;
		((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180003) ctrlSetPosition [SafeZoneX + (SafeZoneW * 0.805), SafeZoneY + (SafezoneH * 0.0605), SafeZoneW * 0.19, SafeZoneH * 0.03]; ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180003) ctrlCommit 0;
		{((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl _x) ctrlSetPosition [SafeZoneX + (SafeZoneW * 0.805), SafeZoneY + (SafeZoneH * 0.10), SafeZoneW * 0.18, SafeZoneH * 0.3]; ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl _x) ctrlCommit 0} forEach [180004, 180100];
		((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180005) ctrlSetPosition [SafeZoneX + (SafeZoneW * 0.805), SafeZoneY + (SafezoneH * 0.41), SafeZoneW * 0.19, SafeZoneH * 0.03]; ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180005) ctrlCommit 0;
		{((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl _x) ctrlSetPosition [SafeZoneX + (SafeZoneW * 0.805), SafeZoneY + (SafezoneH * 0.45), SafeZoneW * 0.18, SafeZoneH * 0.15]; ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl _x) ctrlCommit 0} forEach [180006, 180101];

		//--- Disband button: visible for all players, but only AI can be disbanded
		((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180023) ctrlSetPosition [SafeZoneX + (SafeZoneW * 0.01), SafeZoneY + (SafeZoneH * 0.70), SafeZoneW * 0.14, SafeZoneH * 0.04]; ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180023) ctrlCommit 0;
		((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180023) ctrlShow true;

		//--- Sat cam available?
		_upgrades = (CTI_P_SideJoined) call CTI_CO_FNC_GetSideUpgrades;
		_enable = if (CTI_Base_ControlCenterInRange && Client_AN_Connected && _upgrades select CTI_UPGRADE_SATELLITE > 0) then {true} else {false};
		((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180014) ctrlEnable _enable;
		if (_enable) then {((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180014) ctrlSetPosition [SafeZoneX + (SafeZoneW * 0.31), SafeZoneY + (SafeZoneH * 0.95), SafeZoneW * 0.14, SafeZoneH * 0.04]; ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180014) ctrlCommit 0};

		if (isNil {uiNamespace getVariable "cti_dialog_ui_unitscam_viewmode"}) then {uiNamespace setVariable ["cti_dialog_ui_unitscam_viewmode", 0]};
		_mode = "Normal";
		switch (uiNamespace getVariable "cti_dialog_ui_unitscam_viewmode") do { case 1: {_mode = "NVG"; camUseNVG true }; };
		((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180013) ctrlSetText _mode;

		execVM "Client\GUI\GUI_UnitsCamera.sqf";
	};
	case "onUnitsLBSelChanged": {
    _changeto = _this select 1;

    _group = (uiNamespace getVariable "cti_dialog_ui_unitscam_groups") select _changeto;
    lbClear ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180101);

    _origin = uiNamespace getVariable "cti_dialog_ui_unitscam_origin";
    if (isNil '_origin') then { _origin = objNull };

    //--- Загружаем AI-участников, СРАЗУ фильтруем игроков
    //--- Это гарантирует что индексы списка = индексы массива
    _ais = [];
    {
        if (alive _x && !isPlayer _x) then {
            _ais pushBack _x;
        };
    } forEach ((units _group - [leader _group]) call CTI_CO_FNC_GetLiveUnits);
    
    uiNamespace setVariable ["cti_dialog_ui_unitscam_groups_ai", _ais];
    
    {
        private _digit = _x call CTI_CL_FNC_GetAIDigit;
        private _label = "";
        
        if (vehicle _x != _x) then {
            private _veh = vehicle _x;
            private _vehName = getText (configFile >> "CfgVehicles" >> typeOf _veh >> "displayName");
            private _role = "";
            
            if (driver _veh == _x) then {
                if (_veh isKindOf "Air") then {
                    _role = localize "STR_CREW_PILOT_SHORT";
                } else {
                    _role = localize "STR_CREW_DRIVER_SHORT";
                };
            } else {
                if (commander _veh == _x) then {
                    _role = localize "STR_CREW_COMMANDER_SHORT";
                } else {
                    if (gunner _veh == _x) then {
                        _role = localize "STR_CREW_GUNNER_SHORT";
                    } else {
                        _role = localize "STR_CREW_CARGO_SHORT";
                    };
                };
            };
            
            _label = format ["%1 %2 - %3", _digit, _vehName, _role];
        } else {
            private _className = getText (configFile >> "CfgVehicles" >> typeOf _x >> "displayName");
            _label = format ["%1 %2", _digit, _className];
        };
        
        ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180101) lbAdd _label;
    } forEach _ais;

    if !(isNil {uiNamespace getVariable "cti_dialog_ui_unitscam_origin"}) then {
        uiNamespace setVariable ["cti_dialog_ui_unitscam_origin", nil];
    } else {
        if !(isNull (uiNamespace getVariable "cti_dialog_ui_unitscam_screenselect")) then {
            ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180101) lbSetCurSel (_ais find (uiNamespace getVariable "cti_dialog_ui_unitscam_screenselect"));
            uiNamespace setVariable ["cti_dialog_ui_unitscam_screenselect", objNull];
        } else {
                        if (alive leader _group) then {
                uiNamespace setVariable ["cti_dialog_ui_unitscam_focus", leader _group];
                
                // Камера игроков: встроенная камера юнита (switchCamera) СЛЕДУЕТ за целью,
                // как у ботов в onUnitsAILBSelChanged. Свободная CTI_UnitsCamera через
                // camSetTarget только СМОТРИТ на цель, но не едет за ней - в этом был баг.
                switch (uiNamespace getVariable "cti_dialog_ui_unitscam_camview") do {
                    case "internal": {
                        CTI_UnitsCamera cameraEffect["TERMINATE","BACK"];
                        vehicle (leader _group) switchCamera "INTERNAL";
                    };
                    case "ironsight": {
                        CTI_UnitsCamera cameraEffect["TERMINATE","BACK"];
                        vehicle (leader _group) switchCamera "GUNNER";
                    };
                    case "external": {
                        CTI_UnitsCamera cameraEffect["TERMINATE","BACK"];
                        vehicle (leader _group) switchCamera "EXTERNAL";
                    };
                };
                
                ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180011) ctrlSetText format["Feed: %1", leader _group];
                [leader _group, "cti_dialog_ui_unitscam", 180017] call CTI_UI_SatelitteCamera_LoadEntityInformation;
            };
        };
    };
};
	case "onUnitsAILBSelChanged": {
		_changeto = _this select 1;

		_ai = (uiNamespace getVariable "cti_dialog_ui_unitscam_groups_ai") select _changeto;
		if (alive _ai) then {
			_target = _ai;
			if (vehicle _target != _target) then {_target = vehicle _target};
			uiNamespace setVariable ["cti_dialog_ui_unitscam_focus", _ai];
			
			// Переключаем вид на бота — так же как в onCamChange
			switch (uiNamespace getVariable "cti_dialog_ui_unitscam_camview") do {
				case "internal": {
					CTI_UnitsCamera cameraEffect["TERMINATE","BACK"];
					vehicle _ai switchCamera "INTERNAL";
					uiNamespace setVariable ["cti_dialog_ui_unitscam_camview", "internal"];
				};
				case "ironsight": {
					CTI_UnitsCamera cameraEffect["TERMINATE","BACK"];
					vehicle _ai switchCamera "GUNNER";
					uiNamespace setVariable ["cti_dialog_ui_unitscam_camview", "ironsight"];
				};
				case "external": {
					if (difficultyOption "thirdPersonView" == 1) then {
						CTI_UnitsCamera cameraEffect ["TERMINATE", "BACK"];
						vehicle _ai switchCamera "EXTERNAL";
						uiNamespace setVariable ["cti_dialog_ui_unitscam_camview", "external"];
					};
				};
			};
			
			((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180011) ctrlSetText format["Feed: %1", _ai];
			[_ai, "cti_dialog_ui_unitscam", 180017] call CTI_UI_SatelitteCamera_LoadEntityInformation;
		};
	};
	case "onToggleGroup": {
		_changeto = !(uiNamespace getVariable "cti_dialog_ui_unitscam_showgroups");
		uiNamespace setVariable ["cti_dialog_ui_unitscam_showgroups", _changeTo];

		if (_changeto) then {
			((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180007) ctrlSetText "Hide Teams";
			{((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl _x) ctrlShow true} forEach [180002, 180003, 180004, 180005, 180006, 180100, 180101];
		} else {
			((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180007) ctrlSetText "Show Teams";
			{((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl _x) ctrlShow false} forEach [180002, 180003, 180004, 180005, 180006, 180100, 180101];
		};
	};
	case "onToggleMap": {
		_changeto = !(uiNamespace getVariable "cti_dialog_ui_unitscam_showmap");
		uiNamespace setVariable ["cti_dialog_ui_unitscam_showmap", _changeTo];

		if (_changeto) then {
			((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180008) ctrlSetText "Hide Map";
			{((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl _x) ctrlShow true} forEach [180009, 180010];
		} else {
			((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180008) ctrlSetText "Show Map";
			{((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl _x) ctrlShow false} forEach [180009, 180010];
		};
	};
	case "onToggleInfo": {
		_changeto = !(uiNamespace getVariable "cti_dialog_ui_unitscam_showinfo");
		uiNamespace setVariable ["cti_dialog_ui_unitscam_showinfo", _changeTo];

		if (_changeto) then {
			((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180015) ctrlSetText "Hide Info";
			{((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl _x) ctrlShow true} forEach [180016, 180018];
		} else {
			((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180015) ctrlSetText "Show Info";
			{((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl _x) ctrlShow false} forEach [180016, 180018];
		};
	};
	case "onViewModeChanged": {
		_mode = (uiNamespace getVariable "cti_dialog_ui_unitscam_viewmode") + 1;
		if (_mode > 1) then { _mode = 0 };
		uiNamespace setVariable ["cti_dialog_ui_unitscam_viewmode", _mode];
		switch (_mode) do {
			case 1: {_mode = "NVG"; camUseNVG true};
			default {_mode = "Normal"; camUseNVG false};
		};
		((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180013) ctrlSetText _mode;
	};
	case "onSatelliteCameraJump": {
		_track = uiNamespace getVariable "cti_dialog_ui_unitscam_focus";
		if !(isNil '_track') then {
			if (alive _track) then {
				titleCut["","BLACK IN",1];
				uiNamespace setVariable ["cti_dialog_ui_satcam_origin", _track];
				closeDialog 0;
				createDialog "CTI_RscSatelitteCamera";
			};
		};
	};
	case "onCamChange": {
		_changeto = _this select 1;
		_track = uiNamespace getVariable "cti_dialog_ui_unitscam_focus";

		if !(isNil '_track') then {
			switch (_changeto) do {
				case "ironsight": {
					CTI_UnitsCamera cameraEffect["TERMINATE","BACK"];
					vehicle _track switchCamera "GUNNER";
					uiNamespace setVariable ["cti_dialog_ui_unitscam_camview", "ironsight"];
				};
				case "internal": {
					CTI_UnitsCamera cameraEffect["TERMINATE","BACK"];
					vehicle _track switchCamera "INTERNAL";
					uiNamespace setVariable ["cti_dialog_ui_unitscam_camview", "internal"];
				};
				case "external": {
					if (difficultyOption "thirdPersonView" == 1) then {
						CTI_UnitsCamera cameraEffect ["TERMINATE", "BACK"];
						vehicle _track switchCamera "EXTERNAL";
						uiNamespace setVariable ["cti_dialog_ui_unitscam_camview", "external"];
					};
				};
			};
		};
	};
	case "onUnitDisband": {
      private _dialog = uiNamespace getVariable ["cti_dialog_ui_unitscam", displayNull];
      if (isNull _dialog) exitWith {};
      
      private _aiListCtrl = _dialog displayCtrl 180101;
      private _selection = lbSelection _aiListCtrl;
      private _ais = uiNamespace getVariable ["cti_dialog_ui_unitscam_groups_ai", []];
      private _botsToDelete = [];
      
      // Проверяем права: командир стороны может удалять любых ботов стороны,
      // обычный игрок — только своих
      private _isCommander = call CTI_CL_FNC_IsPlayerCommander;
      
      if (count _selection > 0) then {
          // Мультивыделение — удаляем всех выделенных (если есть права)
          {
              if (_x < count _ais) then {
                  private _who = _ais select _x;
                  if (!isNull _who && alive _who && !isPlayer _who) then {
                      if (_isCommander || {group _who isEqualTo group player}) then {
                          _botsToDelete pushBack _who;
                      };
                  };
              };
          } forEach _selection;
      } else {
          // Ничего не выделено — удаляем того, на ком камера
          private _who = uiNamespace getVariable "cti_dialog_ui_unitscam_focus";
          if (!isNull _who && alive _who && !isPlayer _who) then {
              if (_isCommander || {group _who isEqualTo group player}) then {
                  _botsToDelete pushBack _who;
              };
          };
      };
      
      if (count _botsToDelete == 0) exitWith {};
      
      // === FIX: Отправляем запрос на сервер для удаления (locality safe) ===
      ["SERVER", "Request_DeleteSelectedBot", [_botsToDelete]] call CTI_CO_FNC_NetSend;
      
      // === FIX: Удаляем ботов из локального массива СРАЗУ (не ждём сервер) ===
      // CTI_CO_FNC_NetSend асинхронный — сервер ещё не удалил ботов
      {
          _ais = _ais - [_x];
      } forEach _botsToDelete;
      uiNamespace setVariable ["cti_dialog_ui_unitscam_groups_ai", _ais];
      
      // Обновляем список
      lbClear _aiListCtrl;
      {
          private _digit = _x call CTI_CL_FNC_GetAIDigit;
          private _label = "";
          
          if (vehicle _x != _x) then {
              private _veh = vehicle _x;
              private _vehName = getText (configFile >> "CfgVehicles" >> typeOf _veh >> "displayName");
              private _role = "";
              
              if (driver _veh == _x) then {
                  if (_veh isKindOf "Air") then {
                      _role = localize "STR_CREW_PILOT_SHORT";
                  } else {
                      _role = localize "STR_CREW_DRIVER_SHORT";
                  };
              } else {
                  if (commander _veh == _x) then {
                      _role = localize "STR_CREW_COMMANDER_SHORT";
                  } else {
                      if (gunner _veh == _x) then {
                          _role = localize "STR_CREW_GUNNER_SHORT";
                      } else {
                          _role = localize "STR_CREW_CARGO_SHORT";
                      };
                  };
              };
              
              _label = format ["%1 %2 - %3", _digit, _vehName, _role];
          } else {
              private _className = getText (configFile >> "CfgVehicles" >> typeOf _x >> "displayName");
              _label = format ["%1 %2", _digit, _className];
          };
          
          _aiListCtrl lbAdd _label;
      } forEach _ais;
      
      // Перенаправляем камеру на следующего бота или лидера
      private _groups = uiNamespace getVariable ["cti_dialog_ui_unitscam_groups", []];
      private _curGroupIdx = lbCurSel ((uiNamespace getVariable "cti_dialog_ui_unitscam") displayCtrl 180100);
      if (_curGroupIdx >= 0 && _curGroupIdx < count _groups) then {
          private _group = _groups select _curGroupIdx;
          
          if (count _ais > 0) then {
              private _nextBot = _ais select 0;
              if (alive _nextBot) then {
                  private _camTarget = _nextBot;
                  if (vehicle _camTarget != _camTarget) then { _camTarget = vehicle _camTarget };
                  
                  // Пересоздаём камеру (scheduled — безопасно)
                  if (isNil "CTI_UnitsCamera") then { CTI_UnitsCamera = objNull };
                  if (!isNull CTI_UnitsCamera) then { camDestroy CTI_UnitsCamera };
                  CTI_UnitsCamera = "camera" camCreate getPos _nextBot;
                  CTI_UnitsCamera camSetTarget _camTarget;
                  CTI_UnitsCamera camSetRelPos [0, 2.5, 1.5];
                  CTI_UnitsCamera camCommit 0;
                  
                  uiNamespace setVariable ["cti_dialog_ui_unitscam_focus", _nextBot];
                  (_dialog displayCtrl 180011) ctrlSetText format["Feed: %1", _nextBot];
              };
          } else {
              // Нет живых ботов — переключаемся на лидера группы
              if (alive leader _group) then {
                  private _leaderVeh = vehicle (leader _group);
                  
                  if (isNil "CTI_UnitsCamera") then { CTI_UnitsCamera = objNull };
                  if (!isNull CTI_UnitsCamera) then { camDestroy CTI_UnitsCamera };
                  CTI_UnitsCamera = "camera" camCreate getPos (leader _group);
                  CTI_UnitsCamera camSetTarget _leaderVeh;
                  CTI_UnitsCamera camSetRelPos [0, 2.5, 1.5];
                  CTI_UnitsCamera camCommit 0;
                  
                  uiNamespace setVariable ["cti_dialog_ui_unitscam_focus", leader _group];
                  (_dialog displayCtrl 180011) ctrlSetText format["Feed: %1", leader _group];
              };
          };
      };
};
	case "onRemote": {
		_who = uiNamespace getVariable "cti_dialog_ui_unitscam_focus";
		_dialog = uiNamespace getVariable 'cti_dialog_ui_unitscam';
		if (alive _who ) then {
			if ((player == leader _who) || !(isPlayer leader _who) && call CTI_CL_FNC_IsPlayerCommander )then {
				_who spawn {
					waitUntil {cameraOn == player};
					sleep 0.5;
					player remoteControl _this;
					_this switchCamera "Internal";
				};
				_dialog closeDisplay 1;
			};
		};
	};
	case "onUnitUnflip": {
		_who = uiNamespace getVariable "cti_dialog_ui_unitscam_focus";
		_who_vehicle = vehicle _who;
		if (alive _who && speed _who_vehicle < 5 && (getPos _who_vehicle select 2) < 5 && !isPlayer _who) then {
			_unflip = false;
			if (call CTI_CL_FNC_IsPlayerCommander) then {
				_unflip = true
			} else {
				if (_who in units player) then {_unflip = true};
			};

			if (_unflip) then {
				_who_vehicle setPos [getPos _who_vehicle select 0, getPos _who_vehicle select 1, 1];
				_who_vehicle setVelocity [0,0,1];
			};
		};
	};
	case "onUnload": {
		if (isNil "CTI_UnitsCamera") then { CTI_UnitsCamera = objNull };
		if (!isNull CTI_UnitsCamera) then {
			CTI_UnitsCamera cameraEffect["TERMINATE","BACK"];
			camDestroy CTI_UnitsCamera;
		};
		vehicle player switchCamera (uiNamespace getVariable "cti_dialog_ui_unitscam_camview_in");
		showCinemaBorder true;
	};
};