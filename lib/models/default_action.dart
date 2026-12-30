enum DefaultAction {
  ask('Always ask'),
  copy('Copy to clipboard'),
  share('Share converted link'),
  open('Open link directly'),
  show('Show details');

  final String label;
  const DefaultAction(this.label);
}
