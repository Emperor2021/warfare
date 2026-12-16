/*
    Client\Hint\Hint_TownDefense.sqf
    Подсказка с купленной обороной города при наведении на флаг города
*/

private ["_town", "_found"];

//--- Безопасное получение массива городов
if (isNil "CTI_Towns") exitWith { [] };
if (count CTI_Towns == 0) exitWith { [] };

//--- Ищем город под курсором
_town = objNull;
_found = false;

if (visibleMap) then {
    //--- РЕЖИМ КАРТЫ: курсор мыши карты переводим в мировые координаты.
    //--- Город засчитывается, если курсор в радиусе 150м от центра (флаг в центре).
    //--- Расстояние до игрока НЕ важно — хинт виден с любой точки карты.
    private _mapRadius = 50;
    private _disp = findDisplay 12;
    private _mapCtrl = controlNull;
    if (!isNull _disp) then { _mapCtrl = _disp displayCtrl 51 };
    if (!isNull _mapCtrl) then {
        private _worldPos = _mapCtrl ctrlMapScreenToWorld getMousePosition;
        {
            if (isNull _x) exitWith {};
            if (!_found && {_worldPos distance2D _x <= _mapRadius}) then {
                _town = _x;
                _found = true;
            };
        } forEach CTI_Towns;
    };
} else {
    //--- РЕЖИМ 3D: объект города (логика) курсором не выбирается, прицел попадает во флаг рядом.
    //--- "Наведение" = cursorTarget в радиусе 25м от центра города И игрок в радиусе 20м.
    private _ct = cursorTarget;
    {
        if (isNull _x) exitWith {};
        if (!_found && {!isNull _ct}) then {
            if (_ct distance _x <= 25 && {player distance _x <= 20}) then {
                _town = _x;
                _found = true;
            };
        };
    } forEach CTI_Towns;
};

//--- Если город не найден
if (!_found) exitWith { [] };

//--- Город должен принадлежать стороне игрока
if ((_town getVariable ["cti_town_sideID", -1]) != CTI_P_SideID) exitWith { [] };

//--- Получаем купленную оборону
private ["_units", "_townName"];
_units = _town getVariable ["svb_town_defense_units", []];
_townName = _town getVariable ["cti_town_name", "?"];

//--- Формируем текст подсказки
private ["_text", "_header", "_body", "_footer", "_lang"];

//--- Определяем язык
_lang = "russian";
if (!isNil "CTI_Hint_Language") then {
    _lang = toLower CTI_Hint_Language;
} else {
    private ["_dsgText"];
    _dsgText = localize "STR_DISENGAGE";
    if (_dsgText == "Disengage") then {
        _lang = "english";
    };
};

//--- Footer
if (_lang isEqualTo "russian") then {
    _footer = "<br/><br/><t size='0.9' color='#808080' align='left'>Отключить подсказки: кнопка ~ меню планшета - видео настройки - подсказки.</t>";
} else {
    _footer = "<br/><br/><t size='0.9' color='#808080' align='left'>Disable hints: ~ menu tablet - video settings - hints.</t>";
};

if (count _units > 0) then {
    //--- Есть купленная техника
    private ["_counts", "_lines", "_label", "_count"];
    
    //--- Считаем количество каждого класса
    _counts = createHashMap;
    {
        _counts set [_x, (_counts getOrDefault [_x, 0]) + 1];
    } forEach _units;
    
    //--- Собираем строки списка
    _lines = [];
    {
        private ["_class", "_label", "_count"];
        _class = _x;
        _count = _counts get _class;
        _label = "";
        private _var = missionNamespace getVariable _class;
        if (!isNil "_var" && {_var isEqualType []}) then {
            _label = _var param [7, ""];  // CTI_UNIT_LABEL = 7
        };
        if (_label isEqualTo "") then {
            _label = getText (configFile >> "CfgVehicles" >> _class >> "displayName");
        };
        if (_label isEqualTo "") then { _label = _class };
        _lines pushBack format ["%1 × %2", _label, _count];
    } forEach (keys _counts);
    
    //--- Формируем итоговый текст
        if (_lang isEqualTo "russian") then {
        _header = format ["<t size='1.5' color='#90d5ff' shadow='1' align='center'>Усиление обороны ЧВК</t><br/><t size='1.2' color='#cccccc' align='center'>%1</t>", _townName];
        _body = format ["<br/><t size='1.1' color='#cccccc' align='center'>Куплено: %1</t><br/><br/><t size='1.0' align='left'>%2</t>", count _units, _lines joinString "<br/>"];
    } else {
        _header = format ["<t size='1.5' color='#90d5ff' shadow='1' align='center'>PMC defense augmentation</t><br/><t size='1.2' color='#cccccc' align='center'>%1</t>", _townName];
        _body = format ["<br/><t size='1.1' color='#cccccc' align='center'>Purchased: %1</t><br/><br/><t size='1.0' align='left'>%2</t>", count _units, _lines joinString "<br/>"];
    };
    
    _text = _header + _body + _footer;
} else {
        if (_lang isEqualTo "russian") then {
        _header = format ["<t size='1.5' color='#90d5ff' shadow='1' align='center'>Усиление обороны ЧВК</t><br/><t size='1.2' color='#cccccc' align='center'>%1</t>", _townName];
        _body = "<br/><t size='1.0' color='#aaaaaa' align='center'>Оборона не куплена</t>";
    } else {
        _header = format ["<t size='1.5' color='#90d5ff' shadow='1' align='center'>PMC defense augmentation</t><br/><t size='1.2' color='#cccccc' align='center'>%1</t>", _townName];
        _body = "<br/><t size='1.0' color='#aaaaaa' align='center'>No defense purchased</t>";
    };
    
    _text = _header + _body + _footer;
};

//--- Возвращаем результат
[_text, _town, CTI_P_SideJoined];