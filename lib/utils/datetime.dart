String toMySqlDateTime(DateTime dt) {
  return dt.toIso8601String().substring(0, 19).replaceFirst('T', ' ');
}
