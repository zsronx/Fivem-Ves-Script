const resourceName = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ves';

function parseYouTubeURL(url) {
  if (!url) return null;
  
  let match = url.match(/(?:youtube\.com\/watch\?v=|youtu\.be\/)([a-zA-Z0-9_-]{11})/);
  if (match) return match[1];
    
  match = url.match(/youtube\.com\/embed\/([a-zA-Z0-9_-]{11})/);
  if (match) return match[1];
  
  match = url.match(/youtube\.com\/shorts\/([a-zA-Z0-9_-]{11})/);
  if (match) return match[1];
  
  return null;
}

const audioLayer = (() => {
  const layer = document.createElement('div');
  layer.id = 'ves-audio-layer';
  layer.style.position = 'fixed';
  layer.style.width = '0';
  layer.style.height = '0';
  layer.style.pointerEvents = 'none';
  layer.style.opacity = '0';
  document.body.appendChild(layer);
  return layer;
})();

const YouTubeAPI = {
  ready: typeof window.YT !== 'undefined' && typeof window.YT.Player === 'function',
  loading: false,
  waiters: [],
  ensure() {
    if (this.ready) return Promise.resolve();
    return new Promise((resolve) => {
      this.waiters.push(resolve);
      if (!this.loading) {
        this.loading = true;
        const tag = document.createElement('script');
        tag.src = 'https://www.youtube.com/iframe_api';
        const firstScript = document.getElementsByTagName('script')[0];
        if (firstScript && firstScript.parentNode) {
          firstScript.parentNode.insertBefore(tag, firstScript);
        } else if (document.head) {
          document.head.appendChild(tag);
        }
      }
    });
  },
  onReady() {
    this.ready = true;
    const pending = this.waiters.splice(0);
    pending.forEach((resolve) => resolve());
  }
};

window.onYouTubeIframeAPIReady = () => {
  YouTubeAPI.onReady();
};

const clamp01 = (value) => Math.max(0, Math.min(1, typeof value === 'number' ? value : 0));

function callYouTubeMethod(player, method, ...args) {
  if (!player) return;
  const fn = player[method];
  if (typeof fn !== 'function') return;
  try {
    return fn.apply(player, args);
  } catch (err) {
    console.warn(`[VES] Failed to call YouTube method ${method}`, err);
  }
}

class VehicleAudioPlayer {
  constructor(netId) {
    this.netId = netId;
    this.mediaType = null;
    this.videoElement = null;
    this.youtubePlayer = null;
    this.youtubeContainer = null;
    this.youtubeReady = false;
    this.audioContext = null;
    this.gainNode = null;
    this.lowpassFilter = null;
    this.source = null;
    this.usesWebAudio = false;
    this.lastGain = 1;
    this.lastLowpass = 1;
    this.currentVideoId = null;
    this.currentUrl = null;
  }

  ensureAudioContext() {
    if (this.audioContext) return;
    try {
      this.audioContext = new AudioContext();
      this.gainNode = this.audioContext.createGain();
      this.lowpassFilter = this.audioContext.createBiquadFilter();
      this.lowpassFilter.type = 'lowpass';
      this.lowpassFilter.frequency.value = 20000;
      this.lowpassFilter.Q.value = 0.7;
      this.gainNode.connect(this.lowpassFilter);
      this.lowpassFilter.connect(this.audioContext.destination);
    } catch (err) {
      console.warn('[VES] Failed to create AudioContext', err);
      this.audioContext = null;
    }
  }

  resumeAudioContext() {
    if (this.audioContext && this.audioContext.state === 'suspended') {
      this.audioContext.resume().catch(() => {});
    }
  }

  createVideoElement(url) {
    const video = document.createElement('video');
    video.crossOrigin = 'anonymous';
    video.src = url;
    video.autoplay = false;
    video.loop = false;
    video.controls = false;
    video.preload = 'auto';
    video.style.position = 'absolute';
    video.style.width = '1px';
    video.style.height = '1px';
    video.style.opacity = '0';
    video.volume = 1.0;
    return video;
  }

  connectVideo(video) {
    this.ensureAudioContext();
    if (!this.audioContext) {
      this.usesWebAudio = false;
      return;
    }
    if (this.source) {
      try {
        this.source.disconnect();
      } catch (err) {
        console.warn('[VES] Failed to disconnect previous audio source', err);
      }
      this.source = null;
    }
    try {
      this.source = this.audioContext.createMediaElementSource(video);
      this.source.connect(this.gainNode);
      this.usesWebAudio = true;
      video.volume = 1.0;
      video.muted = false;
    } catch (err) {
      console.warn('[VES] Falling back to element volume control', err);
      this.source = null;
      this.usesWebAudio = false;
    }
  }

  cleanupVideo() {
    if (this.videoElement) {
      try {
        this.videoElement.pause();
        this.videoElement.src = '';
      } catch (err) {}
      if (this.videoElement.parentNode) {
        this.videoElement.parentNode.removeChild(this.videoElement);
      }
      this.videoElement = null;
    }
    if (this.source) {
      try {
        this.source.disconnect();
      } catch (err) {}
      this.source = null;
    }
  }

  cleanupYoutube() {
    if (this.youtubePlayer) {
      callYouTubeMethod(this.youtubePlayer, 'stopVideo');
      callYouTubeMethod(this.youtubePlayer, 'destroy');
    }
    this.youtubePlayer = null;
    this.youtubeReady = false;
    if (this.youtubeContainer && this.youtubeContainer.parentNode) {
      this.youtubeContainer.parentNode.removeChild(this.youtubeContainer);
    }
    this.youtubeContainer = null;
  }

  destroy() {
    this.cleanupVideo();
    this.cleanupYoutube();
    if (this.audioContext) {
      try {
        this.audioContext.close();
      } catch (err) {}
    }
    this.audioContext = null;
  }

  async play(media) {
    if (!media || !media.url) return;
    const youtubeId = parseYouTubeURL(media.url);
    if (youtubeId) {
      if (this.mediaType === 'youtube' && this.currentVideoId === youtubeId && this.youtubePlayer) {
        this.resume();
        return;
      }
      await this.playYouTube(youtubeId);
    } else {
      if (this.mediaType === 'video' && this.currentUrl === media.url && this.videoElement) {
        this.resume();
        return;
      }
      this.playDirect(media.url);
    }
  }

  async playYouTube(videoId) {
    this.cleanupVideo();
    this.mediaType = 'youtube';
    this.currentVideoId = videoId;
    this.currentUrl = null;
    await YouTubeAPI.ensure();
    this.cleanupYoutube();

    this.youtubeContainer = document.createElement('div');
    this.youtubeContainer.id = `ves-youtube-${this.netId}-${Date.now()}`;
    this.youtubeContainer.style.width = '0';
    this.youtubeContainer.style.height = '0';
    audioLayer.appendChild(this.youtubeContainer);

    this.youtubePlayer = new YT.Player(this.youtubeContainer, {
      height: '0',
      width: '0',
      videoId,
      playerVars: {
        autoplay: 1,
        controls: 0,
        disablekb: 1,
        playsinline: 1,
        rel: 0,
        fs: 0,
        modestbranding: 1
      },
      events: {
        onReady: (event) => {
          if (event && event.target) {
            this.youtubePlayer = event.target;
          }
          this.youtubeReady = true;
          callYouTubeMethod(this.youtubePlayer, 'setVolume', [0]);
          callYouTubeMethod(this.youtubePlayer, 'playVideo');
          this.applyYouTubeVolume();
        },
        onStateChange: (event) => {
          if (window.YT && event.data === YT.PlayerState.ENDED) {
            this.mediaType = null;
          }
        }
      }
    });
  }

  playDirect(url) {
    this.cleanupYoutube();
    this.mediaType = 'video';
    this.currentVideoId = null;
    this.currentUrl = url;
    this.cleanupVideo();

    const video = this.createVideoElement(url);
    audioLayer.appendChild(video);
    this.videoElement = video;
    this.connectVideo(video);
    this.resumeAudioContext();
    video.play().catch(() => {});
  }

  pause() {
    if (this.mediaType === 'youtube' && this.youtubePlayer) {
      callYouTubeMethod(this.youtubePlayer, 'pauseVideo');
    } else if (this.videoElement) {
      this.videoElement.pause();
    }
  }

  resume() {
    if (this.mediaType === 'youtube' && this.youtubePlayer) {
      callYouTubeMethod(this.youtubePlayer, 'playVideo');
    } else if (this.videoElement) {
      this.resumeAudioContext();
      this.videoElement.play().catch(() => {});
    }
  }

  stop() {
    if (this.mediaType === 'youtube' && this.youtubePlayer) {
      callYouTubeMethod(this.youtubePlayer, 'stopVideo');
    } else if (this.videoElement) {
      this.videoElement.pause();
      this.videoElement.currentTime = 0;
    }
  }

  setGain(value) {
    const gainValue = clamp01(value);
    this.lastGain = gainValue;
    if (this.mediaType === 'youtube') {
      this.applyYouTubeVolume();
    } else if (this.usesWebAudio && this.gainNode && this.audioContext) {
      const now = this.audioContext.currentTime;
      this.gainNode.gain.cancelScheduledValues(now);
      this.gainNode.gain.setValueAtTime(gainValue, now);
    } else if (this.videoElement) {
      this.videoElement.volume = gainValue;
      this.videoElement.muted = gainValue <= 0.0001;
    }
  }

  setLowpass(value) {
    const lowpassValue = clamp01(value);
    this.lastLowpass = lowpassValue;
    if (this.mediaType === 'youtube') {
      this.applyYouTubeVolume();
      return;
    }
    if (this.usesWebAudio && this.lowpassFilter && this.audioContext) {
      const minFreq = 400;
      const maxFreq = 20000;
      const frequency = minFreq + (maxFreq - minFreq) * lowpassValue;
      const now = this.audioContext.currentTime;
      this.lowpassFilter.frequency.cancelScheduledValues(now);
      this.lowpassFilter.frequency.setValueAtTime(frequency, now);
    }
  }

  applyYouTubeVolume() {
    if (this.mediaType !== 'youtube' || !this.youtubePlayer || !this.youtubeReady) return;
    const lp = typeof this.lastLowpass === 'number' ? this.lastLowpass : 1;
    const shaped = Math.pow(lp, 0.8);
    const minScale = 0.08;
    const scale = minScale + (1 - minScale) * shaped;
    const volume = Math.round(clamp01(this.lastGain * scale) * 100);
    callYouTubeMethod(this.youtubePlayer, 'setVolume', [volume]);
    if (volume <= 0) {
      callYouTubeMethod(this.youtubePlayer, 'mute');
    } else {
      callYouTubeMethod(this.youtubePlayer, 'unMute');
    }
  }

  updateAudio(data) {
    if (typeof data.gain === 'number') {
      this.setGain(data.gain);
    }
    if (typeof data.lowpass === 'number') {
      this.setLowpass(data.lowpass);
    }
    if (data.stateChanged) {
      this.resumeAudioContext();
    }
  }

  getProgress() {
    let position = 0;
    let duration = 0;

    if (this.mediaType === 'youtube' && this.youtubePlayer && this.youtubeReady && window.YT && YT.PlayerState) {
      try {
        const getCurrentTime = this.youtubePlayer.getCurrentTime && this.youtubePlayer.getCurrentTime.bind(this.youtubePlayer);
        const getDuration = this.youtubePlayer.getDuration && this.youtubePlayer.getDuration.bind(this.youtubePlayer);
        if (typeof getCurrentTime === 'function') {
          position = Number(getCurrentTime()) || 0;
        }
        if (typeof getDuration === 'function') {
          duration = Number(getDuration()) || 0;
        }
      } catch (err) {
        console.warn('[VES] Failed to read YouTube progress', err);
      }
    } else if (this.videoElement) {
      try {
        position = Number(this.videoElement.currentTime) || 0;
        duration = Number(this.videoElement.duration) || 0;
      } catch (err) {
        console.warn('[VES] Failed to read media element progress', err);
      }
    }

    return { position, duration };
  }
}

const AudioManager = (() => {
  const players = new Map();

  const getPlayer = (netId) => {
    if (!netId) return null;
    if (!players.has(netId)) {
      players.set(netId, new VehicleAudioPlayer(netId));
    }
    return players.get(netId);
  };

  return {
    handle(data) {
      const netId = data.netId;
      switch (data.action) {
        case 'audio:init':
          getPlayer(netId);
          break;
        case 'audio:destroy':
          this.destroy(netId);
          break;
        case 'audio:play': {
          const player = getPlayer(netId);
          if (player) player.play(data.media);
          break;
        }
        case 'audio:pause': {
          const player = getPlayer(netId);
          if (player) player.pause();
          break;
        }
        case 'audio:stop': {
          const player = getPlayer(netId);
          if (player) player.stop();
          break;
        }
        case 'audio:update': {
          const player = getPlayer(netId);
          if (player) player.updateAudio(data);
          break;
        }
        case 'audio:state':
          break;
        default:
          break;
      }
    },
    destroy(netId) {
      const player = players.get(netId);
      if (player) {
        player.destroy();
        players.delete(netId);
      }
    },
    resumeAll() {
      players.forEach((player) => player.resumeAudioContext());
    },
    getProgress(netId) {
      const player = players.get(netId);
      if (!player) return { position: 0, duration: 0 };
      return player.getProgress();
    }
  };
})();

function isYouTubeURL(url) {
  return parseYouTubeURL(url) !== null;
}

function getYouTubeThumbnail(videoId) {
  if (!videoId) return null;
  return `https://i.ytimg.com/vi/${videoId}/maxresdefault.jpg`;
}

const appState = {
  open: false,
  vehicle: null,
  setup: null,
  queue: [],
  current: null,
  controller: null,
  playback: { position: 0, duration: 0 },
  state: 'idle'
};

const ui = {
  root: document.querySelector('.container'),
  closeBtn: document.querySelector('.close'),
  nowTitle: document.querySelector('.details .title'),
  nowLink: document.querySelector('.details .link span'),
  albumArt: document.querySelector('.logomusic'),
  currentTime: document.querySelector('.details .sec'),
  progressBar: document.querySelector('.details .bar2'),
  volumeBar: document.querySelector('.volume-slider'),
  addBtn: document.querySelector('.add-row .add'),
  searchbar: document.querySelector('.add-url'),
  queueList: document.querySelector('.waitings .itemcontainer'),
  playPauseBtn: document.querySelector('.details .pause'),
  resumeBtn: document.querySelector('.details .resume'),
  backBtn: document.querySelector('.details .back'),
  skipBtn: document.querySelector('.details .skip')
};

function post(action, data = {}) {
  return fetch(`https://${resourceName}/${action}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
    body: JSON.stringify(data)
  });
}

function setVisible(visible) {
  if (!ui.root) return;
  ui.root.style.display = visible ? 'block' : 'none';
}

function formatTime(seconds) {
  if (typeof seconds !== 'number' || !isFinite(seconds) || seconds < 0) return '0:00';
  const m = Math.floor(seconds / 60);
  const s = Math.floor(seconds % 60);
  return `${m}:${s.toString().padStart(2, '0')}`;
}

function renderNowPlaying() {
  if (!ui.nowTitle || !ui.nowLink) return;
  const current = appState.current;
  
  if (!current || !current.url) {
    ui.nowTitle.textContent = 'Idle';
    if (ui.nowLink) ui.nowLink.textContent = '';
    if (ui.albumArt) {
      ui.albumArt.src = 'img/music.png';
    }
    return;
  }
  
  const youtubeId = parseYouTubeURL(current.url);
  if (youtubeId) {
    ui.nowTitle.textContent = current.label || 'YouTube Video';
    if (ui.nowLink) {
      ui.nowLink.textContent = `youtube.com/watch?v=${youtubeId}`;
    }
    
    if (ui.albumArt) {
      const thumbnail = getYouTubeThumbnail(youtubeId);
      ui.albumArt.src = thumbnail;
      ui.albumArt.onerror = () => {
        ui.albumArt.src = 'img/music.png';
        ui.albumArt.onerror = null;
      };
    }
  } else {
    ui.nowTitle.textContent = current.label || current.url;
    if (ui.nowLink) {
      ui.nowLink.textContent = current.url;
    }
    if (ui.albumArt) {
      ui.albumArt.src = 'img/music.png';
    }
  }
}

function renderProgress() {
  if (!ui.currentTime || !ui.progressBar) return;
  const playback = appState.playback || { position: 0, duration: 0 };
  const pos = Number(playback.position) || 0;
  const dur = Number(playback.duration) || 0;
  ui.currentTime.textContent = dur > 0
    ? `${formatTime(pos)} / ${formatTime(dur)}`
    : formatTime(pos);
  const pct = dur > 0 ? Math.max(0, Math.min(100, (pos / dur) * 100)) : 0;
  ui.progressBar.style.width = `${pct}%`;
}

function createQueueRow(item, index) {
  const row = document.createElement('div');
  row.className = 'item';

  const img = document.createElement('img');
  img.src = 'img/music.png';
  img.className = 'itempng';
  
  const youtubeId = parseYouTubeURL(item.url);
  if (youtubeId) {
    const thumbnail = getYouTubeThumbnail(youtubeId);
    img.src = thumbnail;
    img.onerror = () => {
      img.src = 'img/music.png';
      img.onerror = null;
    };
  }
  row.appendChild(img);

  const secondRow = document.createElement('div');
  secondRow.className = 'second-row';

  const itemTitleContainer = document.createElement('div');
  itemTitleContainer.className = 'item-title-container';

  const itemPoint = document.createElement('div');
  itemPoint.className = 'itempoint';
  itemTitleContainer.appendChild(itemPoint);

  const itemTitle = document.createElement('span');
  itemTitle.className = 'item-title';
  if (youtubeId) {
    itemTitle.textContent = item.label || 'YouTube Video';
  } else {
    itemTitle.textContent = item.label || item.url || 'Unknown Media';
  }
  itemTitleContainer.appendChild(itemTitle);

  secondRow.appendChild(itemTitleContainer);

  const link = document.createElement('div');
  link.className = 'link';
  const linkSpan = document.createElement('span');
  const addedBy = item.addedBy;
  if (typeof addedBy === 'number' || (typeof addedBy === 'string' && addedBy.trim() !== '' && /^[0-9]+$/.test(addedBy.trim()))) {
    linkSpan.textContent = `Added by player #${addedBy}`;
  } else if (typeof addedBy === 'string' && addedBy.trim() !== '') {
    linkSpan.textContent = `Added by ${addedBy.trim()}`;
  } else if (youtubeId) {
    linkSpan.textContent = `youtube.com/watch?v=${youtubeId}`;
  } else {
    linkSpan.textContent = item.url || '';
  }
  link.appendChild(linkSpan);
  secondRow.appendChild(link);

  const deleteBtn = document.createElement('div');
  deleteBtn.className = 'delete';
  deleteBtn.innerHTML = `
    <svg width="10" height="10" viewBox="0 0 10 10" fill="none" xmlns="http://www.w3.org/2000/svg">
      <g clip-path="url(#clip0_5_39)">
        <path d="M7.5 2.5L2.5 7.5" stroke="white" stroke-linecap="round" stroke-linejoin="round" />
        <path d="M2.5 2.5L7.5 7.5" stroke="white" stroke-linecap="round" stroke-linejoin="round" />
      </g>
      <defs>
        <clipPath id="clip0_5_39_${index}">
          <rect width="10" height="10" fill="white" />
        </clipPath>
      </defs>
    </svg>
    <span>DELETE</span>
  `;
  deleteBtn.addEventListener('click', () => {
    post('ves:removeQueue', { index: index + 1 });
  });
  secondRow.appendChild(deleteBtn);

  row.appendChild(secondRow);
  return row;
}

function renderQueue() {
  if (!ui.queueList) return;
  ui.queueList.innerHTML = '';
  (appState.queue || []).forEach((item, idx) => {
    ui.queueList.appendChild(createQueueRow(item, idx));
  });
}

function renderAll() {
  setVisible(appState.open);
  if (!appState.open) return;
  renderNowPlaying();
  renderProgress();
  renderQueue();
  updatePlaybackControls();
}

setInterval(() => {
  if (!appState.open || !appState.vehicle) return;
  if (appState.state !== 'playing' && appState.state !== 'paused') return;
  const progress = AudioManager.getProgress(appState.vehicle);
  if (!progress) return;
  const pos = Number(progress.position) || 0;
  const dur = Number(progress.duration) || 0;
  appState.playback.position = pos;
  if (dur > 0) {
    appState.playback.duration = dur;
  }
  renderProgress();
}, 500);

function setDisabled(button, disabled) {
  if (!button) return;
  button.classList.toggle('is-disabled', !!disabled);
}

function isDisabled(button) {
  return !button || button.classList.contains('is-disabled');
}

function updatePlaybackControls() {
  const hasQueue = Array.isArray(appState.queue) && appState.queue.length > 0;
  const hasTrack = !!appState.current;
  const isPlaying = appState.state === 'playing';
  const canTogglePlayPause = hasTrack || hasQueue;

  setDisabled(ui.playPauseBtn, !canTogglePlayPause);
  setDisabled(ui.resumeBtn, true);
  setDisabled(ui.skipBtn, !(hasTrack || hasQueue));
  setDisabled(ui.backBtn, !hasTrack);
}

if (ui.closeBtn) {
  ui.closeBtn.addEventListener('click', () => post('ves:close'));
}

if (ui.volumeBar) {
  ui.volumeBar.addEventListener('input', (e) => {
    const value = parseInt(e.target.value, 10);
    const volume = isNaN(value) ? 1.0 : Math.max(0, Math.min(100, value)) / 100;
    post('ves:setVolume', { volume });
  });
}

if (ui.addBtn && ui.searchbar) {
  let isEnqueuing = false;
  let lastEnqueueTime = 0;
  let lastEnqueueUrl = null;
  
  const enqueue = () => {
    if (isEnqueuing) return;
    
    const url = (ui.searchbar.value || '').trim();
    if (!url) return;
    
    const now = Date.now();
    if (url === lastEnqueueUrl && (now - lastEnqueueTime) < 1500) {
      return;
    }
    
    isEnqueuing = true;
    lastEnqueueTime = now;
    lastEnqueueUrl = url;
    
    post('ves:enqueue', { url }).then(() => {
      ui.searchbar.value = '';
      isEnqueuing = false;
      lastEnqueueUrl = null;
    }).catch(() => {
      isEnqueuing = false;
      lastEnqueueUrl = null;
    });
  };
  
  ui.addBtn.addEventListener('click', enqueue);
  ui.searchbar.addEventListener('keydown', (e) => {
    if (e.key === 'Enter') {
      e.preventDefault();
      enqueue();
    }
  });
}

if (ui.playPauseBtn) {
  ui.playPauseBtn.addEventListener('click', () => {
    if (isDisabled(ui.playPauseBtn)) return;
    if (appState.state === 'playing') {
      post('ves:pause');
    } else {
      post('ves:play');
    }
  });
}

if (ui.resumeBtn) {
  ui.resumeBtn.addEventListener('click', () => {
    if (isDisabled(ui.resumeBtn)) return;
    post('ves:play');
  });
}

if (ui.backBtn) {
  ui.backBtn.addEventListener('click', () => {
    if (isDisabled(ui.backBtn)) return;
    post('ves:previous');
  });
}

if (ui.skipBtn) {
  ui.skipBtn.addEventListener('click', () => {
    if (isDisabled(ui.skipBtn)) return;
    post('ves:skip');
  });
}

window.addEventListener('message', (event) => {
  const data = event.data || {};
  if (data && data.__audio) {
    AudioManager.handle(data);
    return;
  }
  switch (data.action) {
    case 'open': {
      appState.open = true;
      appState.vehicle = data.vehicle || null;
      appState.setup = data.setup || null;
      appState.queue = (data.queue || []);
      appState.current = data.state && data.state.current || null;
      appState.controller = data.state && data.state.controller || null;
      appState.playback = data.state && data.state.playback || { position: 0, duration: 0 };
      appState.state = data.state && data.state.state || 'idle';
      renderAll();
      break;
    }
    case 'close': {
      appState.open = false;
      appState.vehicle = null;
      appState.setup = null;
      appState.queue = [];
      appState.current = null;
      appState.controller = null;
      appState.playback = { position: 0, duration: 0 };
      appState.state = 'idle';
      renderAll();
      break;
    }
    case 'state': {
      appState.current = data.state && data.state.current || appState.current;
      appState.queue = data.state && data.state.queue || appState.queue;
      appState.controller = data.state && data.state.controller || appState.controller;
      appState.playback = data.state && data.state.playback || appState.playback;
      appState.state = data.state && data.state.state || appState.state;
      renderAll();
      break;
    }
    case 'syncVehicle': {
      appState.setup = data.setup || appState.setup;
      appState.queue = data.state && data.state.queue || appState.queue;
      appState.current = data.state && data.state.current || appState.current;
      appState.controller = data.state && data.state.controller || appState.controller;
      appState.playback = data.state && data.state.playback || appState.playback;
      appState.state = data.state && data.state.state || appState.state;
      renderAll();
      break;
    }
    case 'removeVehicle': {
      if (appState.vehicle && data.vehicle === appState.vehicle) {
        appState.open = false;
        renderAll();
      }
      break;
    }
    default:
      break;
  }
});

document.addEventListener('keydown', (e) => {
  if (e.key === 'Escape') {
    post('ves:close');
  }
});

document.addEventListener('click', () => {
  AudioManager.resumeAll();
});

setVisible(false);
fetch(`https://${resourceName}/ves:ready`, { method: 'POST', body: '{}' });
