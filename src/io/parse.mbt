///|
/// A graph in a plain form, which is its adjacency list.
pub fn[G : @moongraph.Topology] text(graph : G) -> String {
  adjacency_list(graph)
}

///|
/// The lines of a text with the byte offset each starts at.
fn lines_of(text : StringView) -> Array[(Int32, String)] {
  let out : Array[(Int32, String)] = []
  let mut at = 0
  let mut start = 0
  while at < text.length() {
    if text[at] == '\n' {
      out.push((start, text.exact_view(start~, end=at).to_owned()))
      at = at + 1
      start = at
    } else {
      at = at + 1
    }
  }
  if start < text.length() {
    out.push((start, text.exact_view(start~, end=text.length()).to_owned()))
  }
  out
}

///|
/// The words of a line, split on spaces and tabs.
fn fields_of(line : StringView) -> Array[String] {
  let out : Array[String] = []
  let mut at = 0
  while at < line.length() {
    while at < line.length() &&
          (line[at] == ' ' || line[at] == '\t' || line[at] == '\r') {
      at = at + 1
    }
    let start = at
    while at < line.length() &&
          line[at] != ' ' &&
          line[at] != '\t' &&
          line[at] != '\r' {
      at = at + 1
    }
    if at > start {
      out.push(line.exact_view(start~, end=at).to_owned())
    }
  }
  out
}

///|
/// Whether the text begins with the prefix.
fn starts_with(text : StringView, prefix : String) -> Bool {
  if text.length() < prefix.length() {
    return false
  }
  let mut same = true
  for i in 0..<prefix.length() {
    if text[i] != prefix[i] {
      same = false
      break
    }
  }
  same
}

///|
/// An integer, or `None` when the text is not one.
fn to_int(text : String) -> Int32? {
  if text.length() == 0 {
    return None
  }
  let mut at = 0
  let mut sign = 1
  if text[0] == '-' {
    sign = -1
    at = 1
  } else if text[0] == '+' {
    at = 1
  }
  if at >= text.length() {
    return None
  }
  let mut value = 0
  while at < text.length() {
    let digit = text[at].to_int() - '0'.to_int()
    if digit < 0 || digit > 9 {
      return None
    }
    value = value * 10 + digit
    at = at + 1
  }
  Some(sign * value)
}

///|
/// A decimal number, or `None` when the text is not one. The exponent form is not needed by
/// any of these formats and is refused rather than half read.
fn to_double(text : String) -> Double? {
  if text.length() == 0 {
    return None
  }
  let mut at = 0
  let mut sign = 1.0
  if text[0] == '-' {
    sign = -1.0
    at = 1
  } else if text[0] == '+' {
    at = 1
  }
  let mut whole = 0.0
  let mut digits = 0
  while at < text.length() {
    let digit = text[at].to_int() - '0'.to_int()
    if digit < 0 || digit > 9 {
      break
    }
    whole = whole * 10.0 + digit.to_double()
    digits = digits + 1
    at = at + 1
  }
  if digits == 0 {
    return None
  }
  if at < text.length() && text[at] == '.' {
    at = at + 1
    let mut scale = 0.1
    while at < text.length() {
      let digit = text[at].to_int() - '0'.to_int()
      if digit < 0 || digit > 9 {
        return None
      }
      whole = whole + digit.to_double() * scale
      scale = scale / 10.0
      at = at + 1
    }
  }
  if at < text.length() {
    return None
  }
  Some(sign * whole)
}
