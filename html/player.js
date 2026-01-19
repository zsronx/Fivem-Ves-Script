const state = {
  current: null,
  playing: false,
  gainNode: null,
  lowpassFilter: null,
  source: null,
  context: null,
  videoElement: null,
  youtubePlayer: null,
  youtubePlayerPromise: null,
  youtubeIframe: null,
  youtubeReady: false,
  syncInterval: null,
  mediaType: null,
  usesWebAudio: false,
  lastGain: 1,
  lastLowpass: 1,
  currentVideoId: null,
  embedMethod: 'iframe_api',
};

const youtubeApiState = {
  ready: typeof YT !== 'undefined' && typeof YT.Player === 'function',
  loading: false,
  waiters: []
};

const YOUTUBE_PLAYER_VARS = {
  autoplay: 1,
  controls: 0,
  disablekb: 1,
  modestbranding: 1,
  playsinline: 1,
  rel: 0,
  iv_load_policy: 3,
  fs: 0,
  enablejsapi: 1,
  mute: 0,
  loop: 0
};

function sendYouTubeIframeCommand(func, args = []) {
  if (!state.youtubeIframe || !state.youtubeIframe.contentWindow) return;
  try {
    state.youtubeIframe.contentWindow.postMessage(JSON.stringify({
      event: 'command',
      func,
      args
    }), '*');
  } catch (err) {
    console.warn('[VES] Failed to send YouTube iframe command:', func, err);
  }
}

function handleYouTubeMessage(event) {
  const origin = typeof event.origin === 'string' ? event.origin : '';
  if (!origin.includes('youtube.com') && !origin.includes('youtube-nocookie.com')) {
    return;
  }
  
  if (!state.youtubeIframe) return;
  
  let data = event.data;
  if (typeof data === 'string') {
    try {
      data = JSON.parse(data);
    } catch (err) {
      return;
    }
  }
  
  if (!data || typeof data !== 'object') return;
  
  if (data.event === 'onStateChange') {
    switch (data.info) {
      case 1:
        state.playing = true;
        state.youtubeReady = true;
        break;
      case 2:
        state.playing = false;
        break;
      case 0:
        state.playing = false;
        postMessage({ action: 'finished' });
        break;
      default:
        break;
    }
  } else if (data.event === 'onReady') {
    state.youtubeReady = true;
    sendYouTubeIframeCommand('playVideo', []);
    applyYouTubeVolume();
  }
}

window.addEventListener('message', handleYouTubeMessage);

function createDirectYouTubeEmbed(videoId, useNoCookie = false) {
  const root = document.getElementById('player-root');
  if (!root) {
    throw new Error('Player root element not found');
  }
  root.innerHTML = '';
  
  const iframe = document.createElement('iframe');
  const domain = useNoCookie ? 'www.youtube-nocookie.com' : 'www.youtube.com';
  const embedParams = new URLSearchParams({
    autoplay: '1',
    controls: '0',
    disablekb: '1',
    modestbranding: '1',
    playsinline: '1',
    rel: '0',
    iv_load_policy: '3',
    fs: '0',
    enablejsapi: '1',
    mute: '0',
    loop: '0'
  });
  
  iframe.src = `https://${domain}/embed/${videoId}?${embedParams.toString()}`;
  iframe.width = '100%';
  iframe.height = '100%';
  iframe.frameBorder = '0';
  iframe.setAttribute('title', 'YouTube video player');
  iframe.allow = 'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share';
  iframe.allowFullscreen = false;
  iframe.referrerPolicy = 'strict-origin-when-cross-origin';
  iframe.style.width = '100%';
  iframe.style.height = '100%';
  iframe.style.border = 'none';
  iframe.id = 'youtube-iframe';
  
  root.appendChild(iframe);
  state.youtubeIframe = iframe;
  state.embedMethod = useNoCookie ? 'direct-nocookie' : 'direct';
  state.youtubeReady = false;
  
  setTimeout(() => {
    sendYouTubeIframeCommand('playVideo', []);
    applyYouTubeVolume();
  }, 500);
  
  console.warn('[VES] Using direct YouTube iframe embed for:', videoId, 'via', domain);
  return iframe;
}

function fallbackToDirectEmbed(videoId) {
  if (!videoId) return null;
  
  try {
    return createDirectYouTubeEmbed(videoId, false);
  } catch (err) {
    console.warn('[VES] Direct embed with youtube.com failed, trying nocookie:', err);
    return createDirectYouTubeEmbed(videoId, true);
  }
}

function handleYouTubePlayerError(errorCode) {
  const fallbackCodes = new Set([2, 5, 100, 101, 150]);
  if (!state.currentVideoId) return false;
  if (!fallbackCodes.has(errorCode)) return false;
  
  console.warn(`[VES] YouTube API error ${errorCode}, falling back to direct iframe`);
  const videoId = state.currentVideoId;
  cleanupYouTubePlayer();
  state.currentVideoId = videoId;
  try {
    fallbackToDirectEmbed(videoId);
    return true;
  } catch (fallbackErr) {
    console.error('[VES] Direct iframe fallback failed:', fallbackErr);
    return false;
  }
}

function isDirectYouTubeEmbed() {
  return state.embedMethod && state.embedMethod.startsWith('direct');
}

function waitForYouTubeAPI() {
  if (youtubeApiState.ready && window.YT && typeof YT.Player === 'function') {
    return Promise.resolve();
  }
  
  return new Promise((resolve) => {
    youtubeApiState.waiters.push(resolve);
    
    if (!youtubeApiState.loading) {
      youtubeApiState.loading = true;
      const tag = document.createElement('script');
      tag.src = 'https://www.youtube.com/iframe_api';
      const firstScriptTag = document.getElementsByTagName('script')[0];
      if (firstScriptTag && firstScriptTag.parentNode) {
        firstScriptTag.parentNode.insertBefore(tag, firstScriptTag);
      } else if (document.head) {
        document.head.appendChild(tag);
      } else {
        document.documentElement.appendChild(tag);
      }
    }
  });
}

window.onYouTubeIframeAPIReady = function() {
  youtubeApiState.ready = true;
  const waiters = youtubeApiState.waiters.splice(0, youtubeApiState.waiters.length);
  waiters.forEach((resolve) => resolve());
};

function handleYouTubeStateChange(event) {
  if (!event || typeof event.data !== 'number' || !window.YT || !YT.PlayerState) {
    return;
  }
  
  switch (event.data) {
    case YT.PlayerState.PLAYING:
      state.playing = true;
      state.youtubeReady = true;
      break;
    case YT.PlayerState.PAUSED:
      state.playing = false;
      break;
    case YT.PlayerState.ENDED:
      state.playing = false;
      postMessage({ action: 'finished' });
      break;
    case YT.PlayerState.CUED:
      state.youtubeReady = true;
      break;
    default:
      break;
  }
}

function ensureYouTubePlayer() {
  if (state.youtubePlayer && typeof state.youtubePlayer.destroy === 'function') {
    return Promise.resolve(state.youtubePlayer);
  }
  
  if (state.youtubePlayerPromise) {
    return state.youtubePlayerPromise;
  }
  
  state.youtubePlayerPromise = new Promise(async (resolve, reject) => {
    try {
      await waitForYouTubeAPI();
      
      const root = document.getElementById('player-root');
      if (!root) {
        throw new Error('Player root element not found');
      }
      
      root.innerHTML = '';
      const container = document.createElement('div');
      container.id = 'youtube-player';
      container.style.width = '100%';
      container.style.height = '100%';
      root.appendChild(container);
      
      const player = new YT.Player(container, {
        height: '100%',
        width: '100%',
        playerVars: Object.assign({}, YOUTUBE_PLAYER_VARS),
        events: {
          onReady: (event) => {
            state.youtubePlayer = event.target;
            state.youtubeReady = true;
            state.embedMethod = 'iframe_api';
            state.youtubeIframe = null;
            state.youtubePlayerPromise = null;
            applyYouTubeVolume();
            resolve(event.target);
          },
          onStateChange: handleYouTubeStateChange,
          onError: (evt) => {
            const code = evt && typeof evt.data === 'number' ? evt.data : null;
            const handled = handleYouTubePlayerError(code);
            if (!handled) {
              console.error('[VES] YouTube player error:', code);
              postMessage({
                action: 'error',
                error: 'Failed to play YouTube video',
                errorCode: 'YOUTUBE_ERROR'
              });
            }
          }
        }
      });
      
      state.youtubePlayer = player;
    } catch (err) {
      state.youtubePlayerPromise = null;
      console.error('[VES] Failed to initialize YouTube player:', err);
      reject(err);
    }
  });
  
  return state.youtubePlayerPromise;
}

async function loadYouTubeVideo(videoId) {
  state.currentVideoId = videoId;
  state.youtubeReady = false;
  state.embedMethod = 'iframe_api';
  
  try {
    const player = await ensureYouTubePlayer();
    
    if (typeof player.loadVideoById === 'function') {
      player.loadVideoById(videoId);
    } else if (typeof player.cueVideoById === 'function') {
      player.cueVideoById(videoId);
    }
    if (typeof player.playVideo === 'function') {
      player.playVideo();
    }
    applyYouTubeVolume();
  } catch (err) {
    console.error('[VES] Failed to load YouTube video via API:', err);
    const fallback = fallbackToDirectEmbed(videoId);
    if (!fallback) {
      throw err;
    }
  }
}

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

function ensureContext() {
  if (!state.context) {
    state.context = new AudioContext();
    state.gainNode = state.context.createGain();
    state.lowpassFilter = state.context.createBiquadFilter();
    state.lowpassFilter.type = 'lowpass';
    state.lowpassFilter.frequency.value = 20000;
    state.lowpassFilter.Q.value = 0.7;
    state.gainNode.connect(state.lowpassFilter);
    state.lowpassFilter.connect(state.context.destination);
  }
}

function computeYouTubeVolumeScale() {
  const lp = typeof state.lastLowpass === 'number' ? state.lastLowpass : 1;
  const minScale = 0.35;
  return Math.max(0, Math.min(1, minScale + (1 - minScale) * lp));
}

function applyYouTubeVolume() {
  if (state.mediaType !== 'youtube') return;
  
  const scale = computeYouTubeVolumeScale();
  const vol01 = Math.max(0, Math.min(1, (typeof state.lastGain === 'number' ? state.lastGain : 1) * scale));
  const youtubeVolume = Math.round(vol01 * 100);
  
  if (
    state.embedMethod === 'iframe_api' &&
    state.youtubePlayer &&
    state.youtubeReady &&
    typeof state.youtubePlayer.setVolume === 'function'
  ) {
    try {
      state.youtubePlayer.setVolume(youtubeVolume);
      if (youtubeVolume <= 0 && typeof state.youtubePlayer.mute === 'function') {
        state.youtubePlayer.mute();
      } else if (typeof state.youtubePlayer.unMute === 'function') {
        state.youtubePlayer.unMute();
      }
    } catch (e) {
      console.warn('[VES] Failed to set YouTube volume via API:', e);
    }
  } else if (isDirectYouTubeEmbed() && state.youtubeIframe) {
    sendYouTubeIframeCommand('setVolume', [youtubeVolume]);
    if (youtubeVolume <= 0) {
      sendYouTubeIframeCommand('mute', []);
    } else {
      sendYouTubeIframeCommand('unMute', []);
    }
  }
}

function resumeAudioContext() {
  if (state.context && state.context.state === 'suspended') {
    state.context.resume().catch(() => {});
  }
}

function createYouTubePlayer(videoId) {
  return loadYouTubeVideo(videoId);
}

function createVideoElement(url) {
  if (state.videoElement) {
    state.videoElement.pause();
    state.videoElement.src = '';
  }
  const video = document.createElement('video');
  video.crossOrigin = 'anonymous';
  video.src = url;
  video.autoplay = false;
  video.loop = false;
  video.controls = false;
  video.preload = 'auto';
  video.style.width = '100%';
  video.style.height = '100%';
  video.style.objectFit = 'cover';
  video.volume = 1.0;
  video.addEventListener('play', () => {
    state.playing = true;
  });
  video.addEventListener('pause', () => {
    state.playing = false;
  });
  video.addEventListener('ended', () => {
    state.playing = false;
    postMessage({ action: 'finished' });
  });
  return video;
}

function connectVideo(video) {
  ensureContext();
  if (!state.context) {
    state.usesWebAudio = false;
    return;
  }
  if (state.source) {
    try {
      state.source.disconnect();
    } catch (err) {
      console.warn('[VES] Failed to disconnect previous audio source', err);
    }
    state.source = null;
  }
  try {
    state.source = state.context.createMediaElementSource(video);
    state.source.connect(state.gainNode);
    state.usesWebAudio = true;
    video.volume = 1.0;
    video.muted = false;
  } catch (err) {
    console.warn('[VES] Falling back to element volume control:', err);
    state.source = null;
    state.usesWebAudio = false;
  }
}

function cleanupYouTubePlayer() {
  if (state.youtubePlayer) {
    try {
      if (typeof state.youtubePlayer.stopVideo === 'function') {
        state.youtubePlayer.stopVideo();
      }
      if (typeof state.youtubePlayer.destroy === 'function') {
        state.youtubePlayer.destroy();
      }
    } catch (e) {
      console.warn('[VES] Failed to cleanup YouTube player:', e);
    }
  }
  state.youtubePlayer = null;
  state.youtubePlayerPromise = null;
  
  if (state.youtubeIframe) {
    try {
      if (state.youtubeIframe.parentNode) {
        state.youtubeIframe.parentNode.removeChild(state.youtubeIframe);
      }
    } catch (err) {
      console.warn('[VES] Failed to remove YouTube iframe:', err);
    }
  }
  state.youtubeIframe = null;
  
  state.youtubeReady = false;
  state.currentVideoId = null;
  state.embedMethod = 'iframe_api';
  
  const root = document.getElementById('player-root');
  if (root) {
    root.innerHTML = '';
  }
}

async function playMedia(item) {
  if (!item || !item.url) return;
  
  const youtubeVideoId = parseYouTubeURL(item.url);
  
  if (youtubeVideoId) {
    console.log('[VES] Starting YouTube playback for:', youtubeVideoId);
    state.mediaType = 'youtube';
    state.youtubeReady = false;
    
    cleanupYouTubePlayer();
    
    try {
      await createYouTubePlayer(youtubeVideoId);
    } catch(e) {
      console.error('[VES] Failed to create YouTube player:', e);
      try {
        fallbackToDirectEmbed(youtubeVideoId);
      } catch (fallbackErr) {
        console.error('[VES] Fallback direct embed failed:', fallbackErr);
        postMessage({ 
          action: 'error', 
          error: 'Failed to load YouTube video',
          errorCode: 'PLAYBACK_FAILED'
        });
      }
    }
  } else {
    const root = document.getElementById('player-root');
    root.innerHTML = '';
    state.mediaType = 'video';
    
    cleanupYouTubePlayer();
    
    const video = createVideoElement(item.url);
    connectVideo(video);
    root.appendChild(video);
    state.videoElement = video;
    if (!state.usesWebAudio && typeof state.lastGain === 'number') {
      video.volume = state.lastGain;
      video.muted = state.lastGain <= 0.0001;
    }
    resumeAudioContext();
    video.play().catch(() => {});
  }
}

function pauseMedia() {
  if (state.mediaType === 'youtube') {
    if (state.embedMethod === 'iframe_api' && state.youtubePlayer && state.youtubeReady) {
      try {
        if (typeof state.youtubePlayer.pauseVideo === 'function') {
          state.youtubePlayer.pauseVideo();
        }
      } catch (e) {
        console.warn('[VES] Failed to pause YouTube video via API:', e);
      }
    } else if (isDirectYouTubeEmbed()) {
      sendYouTubeIframeCommand('pauseVideo', []);
    }
  } else if (state.mediaType === 'video' && state.videoElement) {
    state.videoElement.pause();
  }
}

function resumeMedia() {
  if (state.mediaType === 'youtube') {
    if (state.embedMethod === 'iframe_api' && state.youtubePlayer && state.youtubeReady) {
      try {
        if (typeof state.youtubePlayer.playVideo === 'function') {
          state.youtubePlayer.playVideo();
        }
      } catch (e) {
        console.warn('[VES] Failed to play YouTube video via API:', e);
      }
    } else if (isDirectYouTubeEmbed()) {
      sendYouTubeIframeCommand('playVideo', []);
    }
  } else if (state.mediaType === 'video' && state.videoElement) {
    state.videoElement.play().catch(() => {});
  }
}

function stopMedia() {
  if (state.mediaType === 'youtube') {
    if (state.embedMethod === 'iframe_api' && state.youtubePlayer && state.youtubeReady) {
      try {
        if (typeof state.youtubePlayer.stopVideo === 'function') {
          state.youtubePlayer.stopVideo();
        }
      } catch (e) {
        console.warn('[VES] Failed to stop YouTube video via API:', e);
      }
    } else if (isDirectYouTubeEmbed()) {
      sendYouTubeIframeCommand('stopVideo', []);
    }
  } else if (state.mediaType === 'video' && state.videoElement) {
    state.videoElement.pause();
    state.videoElement.currentTime = 0;
  }
}

function setGain(value) {
  ensureContext();
  value = Math.max(0.0, Math.min(1.0, value));
  state.lastGain = value;
  
  if (state.mediaType === 'youtube') {
    applyYouTubeVolume();
  } else if (state.mediaType === 'video') {
    if (state.usesWebAudio && state.gainNode && state.gainNode.gain) {
      const now = state.context.currentTime;
      state.gainNode.gain.cancelScheduledValues(now);
      state.gainNode.gain.setValueAtTime(value, now);
    }
    if (!state.usesWebAudio && state.videoElement && typeof state.videoElement.volume === 'number') {
      state.videoElement.volume = value;
      state.videoElement.muted = value <= 0.0001;
    }
  }
}

function setLowpass(value) {
  value = Math.max(0.0, Math.min(1.0, value));
  state.lastLowpass = value;

  if (state.mediaType === 'youtube') {
    applyYouTubeVolume();
    return;
  }

  if (state.mediaType === 'video' && state.usesWebAudio) {
    ensureContext();
    const minFreq = 400;
    const maxFreq = 20000;
    const frequency = minFreq + (maxFreq - minFreq) * value;
    if (state.lowpassFilter && state.lowpassFilter.frequency) {
      const now = state.context.currentTime;
      state.lowpassFilter.frequency.cancelScheduledValues(now);
      state.lowpassFilter.frequency.setValueAtTime(frequency, now);
    }
  }
}

async function handleNuiMessage(data) {
  switch (data.action) {
    case 'init':
      break;
    case 'play':
      if (!state.current || state.current.url !== data.media.url) {
        state.current = data.media;
        await playMedia(data.media);
      } else {
        resumeMedia();
      }
      break;
    case 'pause':
      pauseMedia();
      break;
    case 'stop':
      stopMedia();
      break;
    case 'updateAudio':
      if (data.stateChanged) {
        resumeAudioContext();
      }
      if (typeof data.gain === 'number') setGain(data.gain);
      if (typeof data.lowpass === 'number') setLowpass(data.lowpass);
      if (state.mediaType === 'youtube') applyYouTubeVolume();
      break;
    default:
      break;
  }
}

window.addEventListener('message', (event) => {
  let data = event.data;
  if (typeof data === 'string') {
    try {
      data = JSON.parse(data);
    } catch (err) {
      return;
    }
  }

  if (!data || typeof data.action !== 'string') {
    return;
  }

  handleNuiMessage(data);
});

document.addEventListener('click', () => {
  if (state.context && state.context.state === 'suspended') {
    state.context.resume();
  }
});
