import { chooseAiOrder, createGame, executeRound } from './game.js';

const moveNames = {
  up: 'вверх',
  down: 'вниз',
  left: 'влево',
  right: 'вправо',
  stay: 'на месте'
};

const grid = document.querySelector('#grid');
const round = document.querySelector('#round');
const playerHp = document.querySelector('#player-hp');
const enemyHp = document.querySelector('#enemy-hp');
const result = document.querySelector('#result');
const log = document.querySelector('#log');
const execute = document.querySelector('#execute');
const newGame = document.querySelector('#new-game');

let state;
let enemyOrder;
let selectedMove = 'stay';
let selectedAction = 'attack';

function renderGrid() {
  grid.replaceChildren();

  for (let y = 0; y < 5; y += 1) {
    for (let x = 0; x < 5; x += 1) {
      const cell = document.createElement('div');
      cell.className = 'cell';
      const playerHere = state.units.player.x === x && state.units.player.y === y;
      const enemyHere = state.units.enemy.x === x && state.units.enemy.y === y;

      if (playerHere) {
        cell.classList.add('player');
        cell.textContent = 'Вы';
      }
      if (enemyHere) {
        cell.classList.add('enemy');
        cell.textContent = 'ИИ';
      }

      grid.append(cell);
    }
  }
}

function render() {
  round.textContent = state.round;
  playerHp.textContent = state.units.player.hp;
  enemyHp.textContent = state.units.enemy.hp;
  execute.disabled = Boolean(state.winner);
  result.textContent = state.winner === 'player'
    ? 'Победа!'
    : state.winner === 'enemy'
      ? 'Поражение.'
      : state.winner === 'draw'
        ? 'Ничья.'
        : '';
  renderGrid();
}

function addLog(message) {
  const item = document.createElement('li');
  item.textContent = message;
  log.prepend(item);
}

function selectButton(selector, attribute, value) {
  document.querySelectorAll(selector).forEach((button) => {
    button.classList.toggle('active', button.dataset[attribute] === value);
  });
}

document.querySelectorAll('[data-move]').forEach((button) => {
  button.addEventListener('click', () => {
    selectedMove = button.dataset.move;
    selectButton('[data-move]', 'move', selectedMove);
  });
});

document.querySelectorAll('[data-action]').forEach((button) => {
  button.addEventListener('click', () => {
    selectedAction = button.dataset.action;
    selectButton('[data-action]', 'action', selectedAction);
  });
});

execute.addEventListener('click', () => {
  const playerOrder = { move: selectedMove, action: selectedAction };
  const previousRound = state.round;
  const outcome = executeRound(state, playerOrder, enemyOrder);

  addLog(`Раунд ${previousRound}. Вы: ${moveNames[playerOrder.move]}, ${playerOrder.action === 'attack' ? 'атака' : 'защита'}. Противник: ${moveNames[enemyOrder.move]}, ${enemyOrder.action === 'attack' ? 'атака' : 'защита'}.`);

  const movement = outcome.events.find((event) => event.type === 'movement');
  const combat = outcome.events.find((event) => event.type === 'combat');
  addLog(movement.collision ? 'Столкновение: оба юнита остались на местах.' : 'Перемещение выполнено одновременно.');
  addLog(`После перемещения дистанция: ${combat.distance}. Урон: вам ${combat.damage.player}, противнику ${combat.damage.enemy}.`);

  state = outcome.state;
  if (!state.winner) {
    enemyOrder = chooseAiOrder(state);
  }
  render();
});

newGame.addEventListener('click', () => {
  state = createGame();
  enemyOrder = chooseAiOrder(state);
  selectedMove = 'stay';
  selectedAction = 'attack';
  log.replaceChildren();
  result.textContent = '';
  selectButton('[data-move]', 'move', selectedMove);
  selectButton('[data-action]', 'action', selectedAction);
  render();
});

state = createGame();
enemyOrder = chooseAiOrder(state);
render();
