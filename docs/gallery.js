const gallery = document.querySelector('.demo dialog');
if (gallery && gallery.showModal) {
  const image = gallery.querySelector('img');
  for (const link of document.querySelectorAll('.shots a')) {
    link.addEventListener('click', event => {
      if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
      event.preventDefault();
      document.querySelector('.demo video').pause();
      image.src = link.href;
      image.alt = link.querySelector('img').alt;
      gallery.showModal();
    });
  }
  gallery.addEventListener('click', event => {
    if (event.target === gallery) gallery.close();
  });
}
