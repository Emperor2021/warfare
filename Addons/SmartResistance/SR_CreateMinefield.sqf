// Файл: Addons/SmartResistance/SR_CreateMinefield.sqf
/*
    SR Минное поле вокруг города на дорогах.
    До 4 точек по квадрантам вокруг города, на удалении 300-400 м.
    Мины вдоль дороги в шахматном порядке, направленные - сектором от города.
    Одно поле на город за миссию (флаг SR_minefieldDone).
    Мины не удаляются при деактивации города.
    Возвращает: true/false
*/
params [["_town", objNull, [objNull]]];
if (!isServer) exitWith {false};
if (isNull _town) exitWith {false};
// Лимит: поле уже поставлено в этой миссии, повторно не ставить
if (_town getVariable ["SR_minefieldDone", false]) exitWith {false};

private _townPos = getPos _town;

// Стартовый сегмент: ближайший к центру города
private _start = objNull;
private _bestDist = 1e9;
{
    private _d = (getPos _x) distance2D _townPos;
    if (_d < _bestDist) then {_bestDist = _d; _start = _x};
} forEach (_town nearRoads 150);

// Кандидаты-дороги: кольцо 300-400 м по длине дорожного графа
private _candidateRoads = [];
if (!isNull _start) then {
    private _pathLen = createHashMap;
    _pathLen set [str _start, 0];
    private _queue = [[_start, 0]];
    private _guard = 0;
    while {count _queue > 0 && _guard < 3000} do {
        _guard = _guard + 1;
        private _cur = _queue deleteAt 0;
        _cur params ["_road", "_len"];
        if (_len > 450) then {continue};
        if ((_pathLen getOrDefault [str _road, 1e9]) < _len) then {continue};
        if (_len >= 300 && {_len <= 400}) then {_candidateRoads pushBackUnique _road};
        private _roadPos = getPos _road;
        {
            private _next = _x;
            private _newLen = _len + (_roadPos distance (getPos _next));
            if (_newLen <= 450 && {_newLen < (_pathLen getOrDefault [str _next, 1e9])}) then {
                _pathLen set [str _next, _newLen];
                _queue pushBack [_next, _newLen];
            };
        } forEach (roadsConnectedTo _road);
    };
};
// Если граф не нашёл кольцо - берём дороги в кольце 300-400 м ПО ПРЯМОЙ
if (count _candidateRoads == 0) then {
    _candidateRoads = (_town nearRoads 420) select {
        private _d = (getPos _x) distance2D _townPos;
        _d >= 300 && {_d <= 400}
    };
};
// Если и по прямой в кольце дорог нет - расширяем радиус до 600 м
if (count _candidateRoads == 0) then {
    _candidateRoads = (_town nearRoads 620) select {
        private _d = (getPos _x) distance2D _townPos;
        _d >= 300
    };
};

// Выбор до 4 точек по квадрантам вокруг города
private _spots = [];
if (count _candidateRoads > 0) then {
    private _quads = [[], [], [], []];
    {
        private _az = _townPos getDir (getPos _x);
        private _q = (floor (_az / 90)) min 3;
        (_quads select _q) pushBack _x;
    } forEach _candidateRoads;
    {
        if (count _x > 0) then {
            private _road = selectRandom _x;
            private _roadPos = getPos _road;
            private _conns = roadsConnectedTo _road;
            private _dir = 0;
            if (count _conns > 0) then {_dir = _roadPos getDir (getPos (_conns select 0))};
            _spots pushBack [_roadPos, _dir];
        };
    } forEach _quads;
};
// Если дорог нет вообще (островные городки) - случайные точки, но не в воде
if (count _spots == 0) then {
    private _randGuard = 0;
    while {count _spots < 4 && _randGuard < 50} do {
        _randGuard = _randGuard + 1;
        private _p = _townPos getPos [300 + random 100, random 360];
        if (!surfaceIsWater _p) then {_spots pushBack [_p, random 360]};
    };
};

// Мины вдоль дороги в шахматном порядке, направленные - сектором от города
private _created = 0;
private _alongStep = 3;
private _lane = 2.5;
private _count = 6;
private _startAlong = -((_count - 1) * _alongStep) / 2;
{
    _x params ["_p", "_dir"];
    private _latDir = _dir + 90;
    for "_i" from 0 to (_count - 1) do {
        // шахматный порядок вдоль дороги: чётные слева от оси, нечётные справа
        private _laneOff = if ((_i % 2) == 0) then {-_lane} else {_lane};
        private _along = _startAlong + _i * _alongStep;
        private _mPos = _p getPos [_along, _dir];
        _mPos = _mPos getPos [_laneOff, _latDir];
        private _mine = createMine [selectRandom ["ATMine", "ATMine", "SLAMDirectionalMine"], _mPos, [], 0];
        if (!isNull _mine) then {
            // сектор направленной мины от города, навстречу противнику
            _mine setDir (_townPos getDir _mPos);
            resistance revealMine _mine;
            _created = _created + 1;
        };
    };
} forEach _spots;

if (_created == 0) exitWith {false};
// Поле поставлено, повторно не ставить
_town setVariable ["SR_minefieldDone", true, true];
true