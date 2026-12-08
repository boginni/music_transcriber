enum SheetWidthEnum {
  normal(1100),
  wide(1700),
  full(double.infinity);

  const SheetWidthEnum(this.maxWidth);

  final double maxWidth;
}
