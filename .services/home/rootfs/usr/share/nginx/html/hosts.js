'use strict';

// List of the HTTP hosts exposed by Traefik, from its routers API
// (proxied by nginx on /api/http/routers, see default.conf).

var HOSTNAME = /^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$/;
var IDENTIFIER = /[A-Za-z_][A-Za-z0-9_]*/y;
var PER_PAGE = 100;
var MAX_PAGES = 50;

var SIMPLE_ESCAPES = { a: '\x07', b: '\b', f: '\f', n: '\n', r: '\r', t: '\t', v: '\v', '\\': '\\', '"': '"' };

// Decodes the escape sequence at text[i] (the character after the backslash)
// of a Go interpreted string: \n, \", \xHH, \ooo, \uHHHH, \UHHHHHHHH.
// Returns the decoded character and the index after the sequence, or null.
function unescape(text, i) {
  var ch = text.charAt(i);
  if (Object.prototype.hasOwnProperty.call(SIMPLE_ESCAPES, ch)) {
    return { value: SIMPLE_ESCAPES[ch], next: i + 1 };
  }
  var digits = { x: 2, u: 4, U: 8 }[ch];
  var base = 16;
  if (digits === undefined && /[0-7]/.test(ch)) {
    digits = 3;
    base = 8;
    i -= 1;
  }
  var hex = digits === undefined ? '' : text.substr(i + 1, digits);
  var pattern = base === 16 ? /^[0-9a-fA-F]+$/ : /^[0-7]+$/;
  if (hex.length !== digits || !pattern.test(hex)) {
    return null;
  }
  var code = parseInt(hex, base);
  if (code > 0x10ffff || (base === 8 && code > 255)) {
    return null;
  }
  return { value: String.fromCodePoint(code), next: i + 1 + digits };
}

// Splits a Traefik rule into tokens. Strings are Go string literals, between
// backticks or double quotes (https://doc.traefik.io/traefik/reference/routing-configuration/http/routing/rules-and-priority/).
// Returns null when the rule cannot be read.
function tokenize(rule) {
  var tokens = [];
  var i = 0;
  while (i < rule.length) {
    var ch = rule[i];
    if (/\s/.test(ch)) {
      i += 1;
    } else if (ch === '`') {
      var end = rule.indexOf('`', i + 1);
      if (end < 0) {
        return null;
      }
      tokens.push({ type: 'string', value: rule.slice(i + 1, end) });
      i = end + 1;
    } else if (ch === '"') {
      var value = '';
      i += 1;
      while (i < rule.length && rule[i] !== '"') {
        if (rule[i] === '\\') {
          var escaped = unescape(rule, i + 1);
          if (escaped === null) {
            return null;
          }
          value += escaped.value;
          i = escaped.next;
        } else {
          value += rule[i];
          i += 1;
        }
      }
      if (i >= rule.length) {
        return null;
      }
      tokens.push({ type: 'string', value: value });
      i += 1;
    } else if (rule.substr(i, 2) === '&&' || rule.substr(i, 2) === '||') {
      tokens.push({ type: rule.substr(i, 2) });
      i += 2;
    } else if ('(),!'.indexOf(ch) >= 0) {
      tokens.push({ type: ch });
      i += 1;
    } else {
      IDENTIFIER.lastIndex = i;
      var match = IDENTIFIER.exec(rule);
      if (match === null) {
        return null;
      }
      tokens.push({ type: 'identifier', value: match[0] });
      i += match[0].length;
    }
  }
  return tokens;
}

// Hosts of the positive Host() matchers of a rule: not the ones under a
// negation (!Host(`a`), !(Host(`a`) || ...)), not HostRegexp and not text that
// only looks like a matcher inside a string. A rule that cannot be read gives
// no host.
function hostsOfRule(rule) {
  var tokens = tokenize(rule);
  if (tokens === null) {
    return [];
  }
  var pos = 0;
  var hosts = [];

  function peek() {
    return pos < tokens.length ? tokens[pos].type : null;
  }

  function take(type) {
    if (peek() !== type) {
      throw new Error('unexpected token');
    }
    pos += 1;
    return tokens[pos - 1];
  }

  function call(negated) {
    var name = take('identifier').value;
    var args = [];
    take('(');
    if (peek() !== ')') {
      args.push(take('string').value);
      while (peek() === ',') {
        pos += 1;
        args.push(take('string').value);
      }
    }
    take(')');
    if (name === 'Host' && !negated) {
      hosts = hosts.concat(args);
    }
  }

  function unary(negated) {
    if (peek() === '!') {
      pos += 1;
      unary(!negated);
    } else if (peek() === '(') {
      pos += 1;
      or(negated);
      take(')');
    } else {
      call(negated);
    }
  }

  function and(negated) {
    unary(negated);
    while (peek() === '&&') {
      pos += 1;
      unary(negated);
    }
  }

  function or(negated) {
    and(negated);
    while (peek() === '||') {
      pos += 1;
      and(negated);
    }
  }

  try {
    or(false);
    if (pos !== tokens.length) {
      return [];
    }
  } catch (e) {
    return [];
  }
  return hosts;
}

// Hosts of the enabled docker routers, lower-cased (Traefik matches them
// case-insensitively), sorted and without duplicates. The names are checked, as
// they end up in a link.
function hostsFromRouters(routers) {
  var seen = {};
  routers.forEach(function (router) {
    if (router.provider !== 'docker' || router.status !== 'enabled') {
      return;
    }
    hostsOfRule(router.rule).forEach(function (name) {
      var host = name.toLowerCase();
      if (HOSTNAME.test(host)) {
        seen[host] = true;
      }
    });
  });
  return Object.keys(seen).sort();
}

// All the routers of the API, page after page: it answers with 100 routers at
// most, and X-Next-Page holds the number of the next page (1 on the last one).
// An error is better than a partial list when there are too many pages.
function fetchRouters(fetchFn) {
  var routers = [];

  function page(number) {
    var url = '/api/http/routers?per_page=' + PER_PAGE + '&page=' + number;
    return fetchFn(url, { headers: { Accept: 'application/json' } }).then(function (response) {
      if (!response.ok) {
        throw new Error('HTTP ' + response.status);
      }
      return response.json().then(function (items) {
        routers = routers.concat(items);
        var next = Number(response.headers.get('X-Next-Page'));
        if (!(next > number)) {
          return routers;
        }
        if (number >= MAX_PAGES) {
          throw new Error('more than ' + MAX_PAGES + ' pages of routers');
        }
        return page(next);
      });
    });
  }

  return page(1);
}

if (typeof module !== 'undefined') {
  module.exports = { hostsFromRouters: hostsFromRouters, hostsOfRule: hostsOfRule, fetchRouters: fetchRouters };
}

if (typeof document !== 'undefined') {
  (function () {
    var list = document.getElementById('hosts');
    var status = document.getElementById('hosts-status');
    // Links keep the scheme and the port of the current page.
    var port = location.port ? ':' + location.port : '';

    function show(message) {
      status.textContent = message;
      status.hidden = !message;
    }

    function render(hosts) {
      list.textContent = '';
      hosts.forEach(function (host) {
        var item = document.createElement('li');
        var link = document.createElement('a');
        link.href = location.protocol + '//' + host + port + '/';
        link.appendChild(document.getElementById('host-icon').content.cloneNode(true));
        link.appendChild(document.createTextNode(host));
        item.appendChild(link);
        list.appendChild(item);
      });
      show(hosts.length ? '' : 'No HTTP host exposed by Traefik.');
    }

    fetchRouters(fetch)
      .then(function (routers) {
        render(hostsFromRouters(routers));
      })
      .catch(function (error) {
        show('Could not read the Traefik routers (' + error.message + '). Is the router container up?');
      });
  })();
}
