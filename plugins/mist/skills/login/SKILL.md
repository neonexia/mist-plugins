---
name: login
description: Sign in to Mist at the address of your company's Mist. Run by the person with the address as its argument.
argument-hint: <mist-url>
disable-model-invocation: true
allowed-tools: Bash(${CLAUDE_SKILL_DIR}/scripts/login.sh *)
---

The person asked to sign in to Mist. The address they gave (it may be empty): $ARGUMENTS

Do exactly these steps, and nothing else.

1. Check the address. It must be empty, or `https://` followed by a host name and an optional `:port`, made only of
   letters, digits, `.`, `-`, `:` and `/`. If it is anything else, run nothing: tell the person to give the address
   of their Mist, for example `/mist:login https://mist.example.com`, and stop.
2. Tell the person, in one line, that a browser window is opening at their company's sign-in page and that they
   finish the sign-in there.
3. Run this one Bash command, with a timeout of 330000 ms. With an address, put it as one word in single quotes;
   with no address, run the command alone:

       ${CLAUDE_SKILL_DIR}/scripts/login.sh 'https://the.address'

4. Tell the person the result in plain words, in one or two sentences:
   - when it says `Signed in to <address> until <time>`: they are signed in to that Mist until that time, and the
     Mist tools work from the next call;
   - otherwise: what went wrong, in the command's own words, and what to do next. Where the output says
     `mist login <url>` or `mist login`, say `/mist:login <url>` or `/mist:login` instead.
