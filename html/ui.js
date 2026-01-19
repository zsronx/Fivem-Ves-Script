const state = {
  open: false,
  vehicle: null,
  setup: null,
  queue: [],
  current: null,
  controller: null,
  playback: {},
};

const subscribers = new Set();

function emit() {
  for (const fn of subscribers) fn(state);
}

function subscribe(fn) {
  subscribers.add(fn);
  fn(state);
  return () => subscribers.delete(fn);
}

function setState(next) {
  Object.assign(state, next);
  emit();
}

document.body.classList.remove('ves-open');

fetch(`https://${GetParentResourceName()}/ves:ready`, {
  method: 'POST',
  body: '{}',
});

function closeUi() {
  fetch(`https://${GetParentResourceName()}/ves:close`, {
    method: 'POST',
    body: '{}',
  });
}

function request(action, data = {}) {
  return fetch(`https://${GetParentResourceName()}/${action}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
    body: JSON.stringify(data),
  });
}

const app = document.getElementById('app');

function createQueueItem(item, index) {
  const el = document.createElement('div');
  el.className = 'ves-queue__item';

  const info = document.createElement('div');
  info.className = 'ves-queue__info';

  const title = document.createElement('span');
  title.className = 'ves-queue__title';
  title.textContent = item.label || item.url;

  const meta = document.createElement('span');
  meta.className = 'ves-queue__meta';
  if (item.author) {
    meta.textContent = `von ${item.author}`;
  } else {
    meta.textContent = `von Spieler ${item.addedBy || 'Unbekannt'}`;
  }

  const removeBtn = document.createElement('button');
  removeBtn.className = 'ves-button ves-button--ghost';
  removeBtn.textContent = 'Entfernen';
  removeBtn.addEventListener('click', () => request('ves:removeQueue', { index }));

  info.appendChild(title);
  info.appendChild(meta);
  el.appendChild(info);
  el.appendChild(removeBtn);
  return el;
}

function render({ open, setup, queue, current, state: playbackState, controller }) {
  if (!open) {
    document.body.classList.remove('ves-open');
    app.innerHTML = '';
    return;
  }

  document.body.classList.add('ves-open');
  app.innerHTML = '';
  const container = document.createElement('div');
  container.className = 'ves-ui';

  const status = document.createElement('div');
  status.className = `ves-status ${playbackState}`;
  const dot = document.createElement('span');
  dot.className = 'ves-dot';
  status.appendChild(dot);
  const statusText = document.createElement('span');
  statusText.textContent = playbackState === 'playing' ? 'Aktiv' : playbackState === 'paused' ? 'Pausiert' : 'Bereit';
  status.appendChild(statusText);

  const header = document.createElement('div');
  header.className = 'ves-ui__header';

  const titleWrap = document.createElement('div');
  const title = document.createElement('h2');
  title.className = 'ves-ui__title';
  title.textContent = setup?.label || 'Vehicle Entertainment';

  const subtitle = document.createElement('div');
  subtitle.className = 'ves-ui__subtitle';
  subtitle.textContent = controller ? `Controller: ${controller}` : 'Freigegeben';

  titleWrap.appendChild(title);
  titleWrap.appendChild(subtitle);

  const closeBtn = document.createElement('button');
  closeBtn.className = 'ves-button ves-button--ghost';
  closeBtn.textContent = 'Schließen';
  closeBtn.addEventListener('click', closeUi);

  header.appendChild(titleWrap);
  header.appendChild(closeBtn);

  const main = document.createElement('div');
  main.className = 'ves-ui__main';

  const nowPlaying = document.createElement('div');
  nowPlaying.className = 'ves-now-playing';

  const nowLabel = document.createElement('span');
  nowLabel.className = 'ves-now-playing__label';
  nowLabel.textContent = 'Jetzt spielt';

  const nowContent = document.createElement('div');
  nowContent.className = 'ves-now-playing__content';

  const thumb = document.createElement('div');
  thumb.className = 'ves-now-playing__thumbnail';

  const details = document.createElement('div');
  details.className = 'ves-now-playing__details';

  const nowTitle = document.createElement('h3');
  nowTitle.className = 'ves-now-playing__title';
  nowTitle.textContent = current?.label || 'Leerlauf';

  const nowMeta = document.createElement('span');
  nowMeta.className = 'ves-now-playing__meta';
  if (current?.author) {
    nowMeta.textContent = `von ${current.author}`;
  } else if (current?.url) {
    nowMeta.textContent = current.url;
  } else {
    nowMeta.textContent = 'Keine Medien';
  }

  details.appendChild(nowTitle);
  details.appendChild(nowMeta);

  nowContent.appendChild(thumb);
  nowContent.appendChild(details);

  const controls = document.createElement('div');
  controls.className = 'ves-controls';

  const playBtn = document.createElement('button');
  playBtn.className = 'ves-button';
  playBtn.textContent = 'Play';
  playBtn.addEventListener('click', () => request('ves:play'));

  const pauseBtn = document.createElement('button');
  pauseBtn.className = 'ves-button';
  pauseBtn.textContent = 'Pause';
  pauseBtn.addEventListener('click', () => request('ves:pause'));

  const stopBtn = document.createElement('button');
  stopBtn.className = 'ves-button ves-button--danger';
  stopBtn.textContent = 'Stop';
  stopBtn.addEventListener('click', () => request('ves:stop'));

  controls.appendChild(playBtn);
  controls.appendChild(pauseBtn);
  controls.appendChild(stopBtn);
  
  const volumeControl = document.createElement('div');
  volumeControl.className = 'ves-volume-control';
  
  const volumeLabel = document.createElement('label');
  volumeLabel.className = 'ves-volume-label';
  volumeLabel.textContent = 'Lautstärke';
  
  const volumeSlider = document.createElement('input');
  volumeSlider.type = 'range';
  volumeSlider.min = '0';
  volumeSlider.max = '100';
  volumeSlider.value = '100';
  volumeSlider.className = 'ves-volume-slider';
  volumeSlider.addEventListener('input', (e) => {
    const volume = parseInt(e.target.value) / 100;
    request('ves:setVolume', { volume });
  });
  
  volumeControl.appendChild(volumeLabel);
  volumeControl.appendChild(volumeSlider);

  nowPlaying.appendChild(nowLabel);
  nowPlaying.appendChild(nowContent);
  nowPlaying.appendChild(controls);
  nowPlaying.appendChild(volumeControl);

  const queueBox = document.createElement('div');
  queueBox.className = 'ves-queue';

  const queueLabel = document.createElement('span');
  queueLabel.className = 'ves-now-playing__label';
  queueLabel.textContent = 'Warteschlange';

  const queueList = document.createElement('div');
  queueList.className = 'ves-queue__list';
  queue.forEach((item, index) => {
    queueList.appendChild(createQueueItem(item, index + 1));
  });

  queueBox.appendChild(queueLabel);
  queueBox.appendChild(queueList);

  main.appendChild(nowPlaying);
  main.appendChild(queueBox);

  const footer = document.createElement('div');
  footer.className = 'ves-ui__footer';

  const input = document.createElement('input');
  input.className = 'ves-input';
  input.placeholder = 'Media URL...';

  const addButton = document.createElement('button');
  addButton.className = 'ves-button';
  addButton.textContent = 'Zur Liste';
  addButton.addEventListener('click', () => {
    if (!input.value) return;
    request('ves:enqueue', { url: input.value }).then(() => {
      input.value = '';
    });
  });

  footer.appendChild(input);
  footer.appendChild(addButton);

  container.appendChild(header);
  container.appendChild(status);
  container.appendChild(main);
  container.appendChild(footer);

  app.appendChild(container);
}

window.addEventListener('message', (event) => {
  const { action } = event.data;
  switch (action) {
    case 'open':
      setState({
        open: true,
        vehicle: event.data.vehicle,
        setup: event.data.setup,
        queue: event.data.queue || [],
        current: event.data.state?.current || null,
        controller: event.data.state?.controller || null,
        state: event.data.state?.state || 'idle',
      });
      break;
    case 'close':
      setState({ open: false, vehicle: null, setup: null, queue: [], current: null, controller: null, state: 'idle' });
      document.body.classList.remove('ves-open');
      break;
    case 'state':
      setState({
        current: event.data.state?.current || null,
        queue: event.data.state?.queue || [],
        controller: event.data.state?.controller || null,
        state: event.data.state?.state || 'idle',
      });
      break;
    case 'syncVehicle':
      setState({
        setup: event.data.setup,
        queue: event.data.state?.queue || [],
        current: event.data.state?.current || null,
        controller: event.data.state?.controller || null,
        state: event.data.state?.state || 'idle',
      });
      break;
    case 'removeVehicle':
      if (state.vehicle === event.data.vehicle) {
        setState({ open: false });
      }
      break;
    default:
      break;
  }
});

subscribe(render);

document.addEventListener('keydown', (event) => {
  if (event.key === 'Escape') {
    closeUi();
  }
});

