export const MOVES = {
  up: { x: 0, y: -1 },
  down: { x: 0, y: 1 },
  left: { x: -1, y: 0 },
  right: { x: 1, y: 0 },
  stay: { x: 0, y: 0 }
};

export function createGame() {
  return {
    round: 1,
    winner: null,
    units: {
      player: { x: 0, y: 2, hp: 3 },
      enemy: { x: 4, y: 2, hp: 3 }
    }
  };
}

export function manhattan(a, b) {
  return Math.abs(a.x - b.x) + Math.abs(a.y - b.y);
}

export function chooseAiOrder(state) {
  const enemy = state.units.enemy;
  const player = state.units.player;

  const distance = manhattan(enemy, player);
  if (distance <= 2) {
    return { move: 'stay', action: 'attack' };
  }

  const dx = player.x - enemy.x;
  const dy = player.y - enemy.y;
  let move = 'stay';

  if (dx !== 0 && Math.abs(dx) >= Math.abs(dy)) {
    move = dx > 0 ? 'right' : 'left';
  } else if (dy !== 0) {
    move = dy > 0 ? 'down' : 'up';
  }

  return { move, action: 'attack' };
}

function targetPosition(unit, move) {
  const delta = MOVES[move];
  if (!delta) {
    throw new Error(`Unknown move: ${move}`);
  }

  const x = unit.x + delta.x;
  const y = unit.y + delta.y;

  if (x < 0 || x >= 5 || y < 0 || y >= 5) {
    return { x: unit.x, y: unit.y };
  }

  return { x, y };
}

function samePosition(a, b) {
  return a.x === b.x && a.y === b.y;
}

export function executeRound(state, playerOrder, enemyOrder) {
  if (state.winner) {
    throw new Error('The game is already over');
  }

  if (!MOVES[playerOrder.move] || !MOVES[enemyOrder.move]) {
    throw new Error('Unknown move');
  }

  if (!['attack', 'defend'].includes(playerOrder.action) || !['attack', 'defend'].includes(enemyOrder.action)) {
    throw new Error('Unknown combat action');
  }

  const next = structuredClone(state);
  const player = state.units.player;
  const enemy = state.units.enemy;
  const playerTarget = targetPosition(player, playerOrder.move);
  const enemyTarget = targetPosition(enemy, enemyOrder.move);
  const collision = samePosition(playerTarget, enemyTarget)
    || (samePosition(playerTarget, enemy) && samePosition(enemyTarget, player));

  if (collision) {
    next.units.player.x = player.x;
    next.units.player.y = player.y;
    next.units.enemy.x = enemy.x;
    next.units.enemy.y = enemy.y;
  } else {
    next.units.player.x = playerTarget.x;
    next.units.player.y = playerTarget.y;
    next.units.enemy.x = enemyTarget.x;
    next.units.enemy.y = enemyTarget.y;
  }

  const events = [{ type: 'movement', collision }];
  const distance = manhattan(next.units.player, next.units.enemy);
  const damage = { player: 0, enemy: 0 };

  if (distance === 1) {
    if (playerOrder.action === 'attack') {
      damage.enemy = enemyOrder.action === 'defend' ? 0 : 1;
    }
    if (enemyOrder.action === 'attack') {
      damage.player = playerOrder.action === 'defend' ? 0 : 1;
    }
  }

  next.units.player.hp = Math.max(0, next.units.player.hp - damage.player);
  next.units.enemy.hp = Math.max(0, next.units.enemy.hp - damage.enemy);
  events.push({ type: 'combat', distance, damage });

  const playerDown = next.units.player.hp === 0;
  const enemyDown = next.units.enemy.hp === 0;

  if (playerDown || enemyDown) {
    next.winner = playerDown && enemyDown ? 'draw' : playerDown ? 'enemy' : 'player';
  } else {
    next.round = state.round + 1;
  }

  return { state: next, events };
}
