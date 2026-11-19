/// Which SMS a genga://add link was read from, and the account it belongs to.
enum SmsSource {
  momo('mtn_momo', 'MoMo'),
  equity('equity', 'Equity');

  const SmsSource(this.brandId, this.label);

  final String brandId;
  final String label;
}
