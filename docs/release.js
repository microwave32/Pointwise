// The release page remains usable if the API is unavailable or rate-limited.
async function loadRelease() {
  const response = await fetch('https://api.github.com/repos/microwave32/Pointwise/releases/latest', {
    credentials: 'omit', signal: AbortSignal.timeout(6000)
  });
  if (!response.ok) return;
  const release = await response.json();
  const disk = release.assets.find(asset =>
    /^Pointwise-.*-Universal\.dmg$/i.test(asset.name) &&
    asset.state === 'uploaded' &&
    asset.browser_download_url.startsWith('https://github.com/microwave32/Pointwise/releases/download/')
  );
  if (!disk) return;
  document.querySelectorAll('.download').forEach(link => {
    link.href = disk.browser_download_url;
  });
  document.querySelector('[data-version]').textContent = release.tag_name;
}
loadRelease().catch(() => {});
