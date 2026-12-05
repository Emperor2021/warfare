/*
    Функция: CTI_UI_Artillery_BurstFire
    Назначение: огневая задача заданным количеством снарядов с контролем фактического расхода

    Параметры:
    0: OBJECT - орудие
    1: ARRAY  - позиция цели
    2: STRING - класс магазина
    3: SCALAR - сколько снарядов отстрелять
    4: SCALAR - минимальная дальность
    5: SCALAR - максимальная дальность
*/

params [
    ["_artillery", objNull, [objNull]],
    ["_target", [0,0,0], [[]]],
    ["_magazine", "", [""]],
    ["_shots", 0, [0]],
    ["_rangeMin", 0, [0]],
    ["_rangeMax", 0, [0]]
];

// Проверка входных данных
if (isNull _artillery) exitWith {};
if (!alive _artillery) exitWith {};
if (_magazine isEqualTo "") exitWith {};
if (_shots <= 0) exitWith {};
if (count _target < 2) exitWith {};

// Защита от повторного запуска по тому же орудию
if (_artillery getVariable ["cti_artillery_firing", false]) exitWith {};

// Функция подсчёта снарядов конкретного магазина в технике
private _fnc_ammoCount = {
    params ["_veh", "_mag"];
    private _sum = 0;
    {
        if ((_x select 0) isEqualTo _mag) then {
            _sum = _sum + (_x select 1);
        };
    } forEach (magazinesAmmo _veh);
    _sum
};

// Получение реального времени перезарядки из конфига
private _reloadTime = 0;
{
    private _weapon = _x;
    private _weaponMags = getArray (configFile >> "CfgWeapons" >> _weapon >> "magazines");
    if (_magazine in _weaponMags) exitWith {
        _reloadTime = getNumber (configFile >> "CfgWeapons" >> _weapon >> "reloadTime");
    };
} forEach (weapons _artillery);

if (_reloadTime <= 0) then { _reloadTime = 8 };

// Время на один снаряд с запасом на подачу и рассинхрон
private _timePerRound = _reloadTime + 2;
private _idleLimit = (_timePerRound * 2) + 10;

// Размер серии по типу орудия
private _burstSize = 8;

if (_artillery isKindOf "StaticMortar") then {
    _burstSize = 8;
};

if ((_artillery isKindOf "B_MBT_01_arty_base_F") || {_artillery isKindOf "O_MBT_02_arty_base_F"}) then {
    _burstSize = 8;
};

if ((_artillery isKindOf "B_MBT_01_mlrs_base_F") || {_artillery isKindOf "Truck_02_MRL_base_F"}) then {
    _burstSize = 12;
};

// Получаем доступный боезапас
private _available = [_artillery, _magazine] call _fnc_ammoCount;
private _remaining = _shots min _available;

if (_remaining <= 0) exitWith {};

// Помечаем орудие как стреляющее
_artillery setVariable ["cti_artillery_firing", true, true];

private _totalFired = 0;
private _abort = "";

// Основной цикл стрельбы сериями
while {(_remaining > 0) && {alive _artillery}} do {

    // Проверка возможности стрельбы
    if !([_artillery, _magazine, _target, _rangeMin, _rangeMax] call CTI_UI_Artillery_CanFire) exitWith {
        _abort = "target out of range";
    };

    private _ammoBefore = [_artillery, _magazine] call _fnc_ammoCount;

    if (_ammoBefore <= 0) exitWith {
        _abort = "no ammo left";
    };

    // Сколько снарядов хотим выпустить в этой серии
    private _want = (_remaining min _burstSize) min _ammoBefore;

    // Отдаём команду на стрельбу
    _artillery doArtilleryFire [_target, _magazine, _want];

    // Ждём фактического расхода снарядов, а не тупой sleep
    private _deadline = time + (_want * _timePerRound) + 20;
    private _lastAmmo = _ammoBefore;
    private _lastChange = time;

    waitUntil {
        sleep 0.5;

        private _now = [_artillery, _magazine] call _fnc_ammoCount;

        if (_now != _lastAmmo) then {
            _lastAmmo = _now;
            _lastChange = time;
        };

        // Выходим, когда:
        // 1. Выпущено нужное количество снарядов
        // 2. Превышен дедлайн
        // 3. Орудие уничтожено
        // 4. Снаряды не расходуются слишком долго
        ((_ammoBefore - _now) >= _want)
        || {time > _deadline}
        || {!alive _artillery}
        || {(_now < _ammoBefore) && {(time - _lastChange) > _idleLimit}}
    };

    // Считаем фактически выпущенные снаряды
    private _ammoAfter = [_artillery, _magazine] call _fnc_ammoCount;
    private _fired = _ammoBefore - _ammoAfter;
    if (_fired < 0) then { _fired = 0 };

    _totalFired = _totalFired + _fired;
    _remaining = _remaining - _fired;

    // Если снаряды не расходуются - выходим
    if (_fired <= 0) exitWith {
        _abort = "gun is not firing";
    };
};

// Снимаем флаг стрельбы
_artillery setVariable ["cti_artillery_firing", false, true];

// Обновление интерфейса после стрельбы
[] spawn {
    sleep 1;
    [] call CTI_UI_Artillery_RefreshInfo;
    sleep 2;
    [] call CTI_UI_Artillery_RefreshInfo;
};