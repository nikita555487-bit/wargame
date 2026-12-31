extends RefCounted

const GRID_SIZE = 7
const SQUAD_BUDGET = 1000
const MAX_SAVED_SQUADS = 20
const UNIT_TYPES = {
    "light_infantry": {
        "name": "Лёгкая пехота",
        "short": "ЛП",
        "cost": 100,
        "hp": 40,
        "speed": 2,
        "defense": 0,
        "vision": 3,
        "mass": 1,
        "fighters": 4,
        "weapons": [
            {"id": "rifle", "name": "Автомат", "damage": 5, "range": 1}
        ]
    },
    "heavy_infantry": {
        "name": "Тяжёлая пехота",
        "short": "ТП",
        "cost": 150,
        "hp": 60,
        "speed": 1,
        "defense": 1,
        "vision": 2,
        "mass": 2,
        "fighters": 5,
        "weapons": [
            {"id": "rifle", "name": "Винтовка", "damage": 5, "range": 1}
        ]
    },
    "light_vehicle": {
        "name": "Лёгкая техника",
        "short": "ЛТ",
        "cost": 200,
        "hp": 50,
        "speed": 3,
        "defense": 1,
        "vision": 3,
        "mass": 5,
        "fighters": 1,
        "weapons": [
            {"id": "autocannon", "name": "Автопушка", "damage": 10, "range": 1}
        ]
    },
    "medium_vehicle": {
        "name": "Средняя техника",
        "short": "СТ",
        "cost": 300,
        "hp": 70,
        "speed": 2,
        "defense": 2,
        "vision": 2,
        "mass": 10,
        "fighters": 1,
        "weapons": [
            {"id": "cannon", "name": "Пушка", "damage": 15, "range": 1}
        ]
    },
    "heavy_vehicle": {
        "name": "Тяжёлая техника",
        "short": "TT",
        "cost": 450,
        "hp": 100,
        "speed": 1,
        "defense": 3,
        "vision": 2,
        "mass": 20,
        "fighters": 1,
        "weapons": [
            {"id": "heavy_cannon", "name": "Тяжёлая пушка", "damage": 20, "range": 1}
        ]
    },
    "artillery": {
        "name": "Артиллерия",
        "short": "АР",
        "cost": 350,
        "hp": 40,
        "speed": 1,
        "defense": 0,
        "vision": 2,
        "mass": 8,
        "fighters": 1,
        "weapons": [
            {"id": "howitzer", "name": "Гаубица", "damage": 15, "range": 3}
        ]
    }
}

static func template(unit_type: String) -> Dictionary:
    if not UNIT_TYPES.has(unit_type):
        return {}
    return UNIT_TYPES[unit_type].duplicate(true)

static func squad_cost(units: Array) -> int:
    var total = 0
    for unit_type in units:
        var unit_template: Dictionary = template(str(unit_type))
        if unit_template.is_empty():
            return -1
        total += int(unit_template["cost"])
    return total

static func valid_squad(units: Array) -> bool:
    if units.is_empty():
        return false
    var cost: int = squad_cost(units)
    return cost >= 0 and cost <= SQUAD_BUDGET
