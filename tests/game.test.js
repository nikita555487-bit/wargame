import test from 'node:test';
import assert from 'node:assert/strict';
import { chooseAiOrder, createGame, executeRound, manhattan } from '../src/game.js';

function adjacentGame() {
  const state = createGame();
  state.units.player = { x: 1, y: 1, hp: 3 };
  state.units.enemy = { x: 2, y: 1, hp: 3 };
  return state;
}

test('attacks are applied simultaneously', () => {
  const state = adjacentGame();
  const { state: next, events } = executeRound(
    state,
    { move: 'stay', action: 'attack' },
    { move: 'stay', action: 'attack' }
  );

  assert.equal(next.units.player.hp, 2);
  assert.equal(next.units.enemy.hp, 2);
  assert.equal(next.round, 2);
  assert.deepEqual(events.at(-1).damage, { player: 1, enemy: 1 });
  assert.equal(state.units.player.hp, 3);
});

test('defense blocks incoming damage', () => {
  const { state: next } = executeRound(
    adjacentGame(),
    { move: 'stay', action: 'attack' },
    { move: 'stay', action: 'defend' }
  );

  assert.equal(next.units.player.hp, 3);
  assert.equal(next.units.enemy.hp, 3);
});

test('attacks miss when units are not adjacent', () => {
  const { state: next } = executeRound(
    createGame(),
    { move: 'stay', action: 'attack' },
    { move: 'stay', action: 'attack' }
  );

  assert.equal(next.units.player.hp, 3);
  assert.equal(next.units.enemy.hp, 3);
});

test('swapping positions is resolved as a collision', () => {
  const state = adjacentGame();
  const { state: next, events } = executeRound(
    state,
    { move: 'right', action: 'defend' },
    { move: 'left', action: 'defend' }
  );

  assert.deepEqual(next.units.player, state.units.player);
  assert.deepEqual(next.units.enemy, state.units.enemy);
  assert.equal(events[0].collision, true);
});

test('moving into the same cell is resolved as a collision', () => {
  const state = createGame();
  state.units.player = { x: 1, y: 1, hp: 3 };
  state.units.enemy = { x: 3, y: 1, hp: 3 };
  const { state: next, events } = executeRound(
    state,
    { move: 'right', action: 'defend' },
    { move: 'left', action: 'defend' }
  );

  assert.deepEqual(next.units.player, state.units.player);
  assert.deepEqual(next.units.enemy, state.units.enemy);
  assert.equal(events[0].collision, true);
});

test('lethal simultaneous damage produces a draw', () => {
  const state = adjacentGame();
  state.units.player.hp = 1;
  state.units.enemy.hp = 1;
  const { state: next } = executeRound(
    state,
    { move: 'stay', action: 'attack' },
    { move: 'stay', action: 'attack' }
  );

  assert.equal(next.winner, 'draw');
  assert.equal(next.units.player.hp, 0);
  assert.equal(next.units.enemy.hp, 0);
});

test('AI moves toward the player and holds at combat distance', () => {
  const state = createGame();
  assert.deepEqual(chooseAiOrder(state), { move: 'left', action: 'attack' });

  state.units.enemy = { x: 2, y: 2, hp: 3 };
  assert.equal(manhattan(state.units.enemy, state.units.player), 2);
  assert.deepEqual(chooseAiOrder(state), { move: 'stay', action: 'attack' });
});

test('invalid orders are rejected', () => {
  assert.throws(
    () => executeRound(createGame(), { move: 'jump', action: 'attack' }, { move: 'stay', action: 'attack' }),
    /Unknown move/
  );
  assert.throws(
    () => executeRound(createGame(), { move: 'stay', action: 'flee' }, { move: 'stay', action: 'attack' }),
    /Unknown combat action/
  );
});
