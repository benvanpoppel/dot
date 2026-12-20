# Backgammon: the rules, for playing on Dot

This explains backgammon from scratch, with the board as Dot shows it.
Backgammon in Dot's manual says which keys do what. In Dot,
`backgammon/rules` opens this.

## The aim

You and Dot each have 15 checkers. Both of you race them round the
board in opposite directions, into your own home board and then off
it. Whoever bears off all 15 first wins. On the way, you can block
each other and knock each other's checkers back to the start.

## The board

The board has 24 points, the places where checkers stand. On Dot's
line they run from 1 at the left to 24 at the right, numbered from your
side.

- You move leftwards, from 24 towards 1.
- Points 1 to 6, at the left, are your **home board**.
- Dot moves the other way, rightwards from 1 towards 24. Its home
  board is 19 to 24, at the right.
- Between 12 and 13 is the **bar**, where hit checkers wait.
- At each end is an **off** cell, where checkers go when they're borne
  off: yours at the left end, Dot's at the right.

## The start

Your checkers start as:

| Point | Checkers |
| --- | --- |
| 24 | 2, the furthest back, in Dot's home board |
| 13 | 5 |
| 8 | 3 |
| 6 | 5, in your home board |

Dot's are the mirror image: 2 on 1, 5 on 12, 3 on 17, 5 on 19.

Each side rolls one die, and the higher roll starts, playing the two
numbers rolled. After that, you take turns, each rolling two dice.

## Moving

Each die is a separate move of that many points. With a 5 and a 2, you
can move one checker 5 and another 2, or one checker 5 and then the
same one 2 more: 7 in all, in two hops.

A **double**, two dice the same, is played four times. Double 3s are
four moves of 3.

Where a checker can land:

- **An empty point:** yes.
- **A point with your own checkers:** yes, however many are there.
- **A point with one of Dot's checkers:** yes. That's a **hit**: Dot's
  checker goes to the bar.
- **A point with two or more of Dot's checkers:** no. That point is
  **made**, or blocked, and you can't land there. You can jump over it
  if the landing points are open, so a 7 made as 5 then 2 needs the
  point after 5 or after 2 to be open as well as where it ends.

You must play both dice if there's any way to. If you can play only
one, you play that one. If you can play either but not both, you must
play the higher. Dot only lets you make moves the rules allow, so you
can't go wrong. If you've rolled no move at all, the turn passes.

## Being hit: the bar

A hit checker goes to the bar, and has to come all the way round
again. While you have a checker on the bar, you can't move anything
else until it has come back in.

It comes in to **Dot's home board**, at the right end: a 1 brings it in
on point 24, a 2 on 23, and so on, up to a 6 on point 19. The point it
comes in on has to be open, by the same rule as any landing. If neither
die gives an open point, your turn is gone.

It works the same way for Dot: its hit checkers come in to your home
board, at the left.

## Bearing off

Once all 15 of your checkers are in your home board, points 1 to 6,
you can start bearing them off.

- A die takes off a checker from the point of that number: a 4 takes
  one off point 4.
- If that point is empty, you can use the die to move a checker inside
  the home board instead.
- A die higher than your highest checker takes off the highest one. If
  your furthest checker is on 3 and you roll a 6, the 6 takes it off.

If a checker of yours is hit while you're bearing off, you must bring
it back in and all the way home before you bear off any more.

## Winning

The first to bear off all 15 wins:

- **1 point** for an ordinary win.
- **2 points**, a **gammon**, if the loser hasn't borne off any.
- **3 points**, a **backgammon**, if the loser hasn't borne off any and
  still has a checker on the bar or in the winner's home board.

Real backgammon has a doubling cube, which raises the stakes during a
game. Dot leaves it out.

## Words you'll meet

| Word | Meaning |
| --- | --- |
| blot | A single checker on a point: it can be hit |
| point | A place on the board; to make a point is to have two or more checkers on it |
| prime | Several made points in a row: a wall the other side can't get past (six in a row can't be passed at all) |
| anchor | A point you've made in the other side's home board, so your back checkers are safe there |
| pips | How far a side has to go to bear everything off: add up each checker's point number; p tells you both counts |
| 13/7 | A move from point 13 to point 7; 13/7* means it hit |

## First tips

- **Make points, especially in your home board.** Two checkers on a
  point are safe and block Dot. Your 5 point and 4 point are the most
  valuable, then the 7 point, just outside your home board.
- **Don't leave blots near Dot's checkers.** A blot is easiest to hit
  from 6 points or fewer away. Further than that, Dot needs both dice
  together, and that's much less likely.
- **Get your back checkers moving.** The two on 24 can get trapped
  behind Dot's points if you leave them too long.
- **Hitting is usually good.** A hit costs Dot all the ground that
  checker had covered, and it can't move anything else until it's back.
- **When you're well ahead in the race,** stop fighting and just run
  home safely. p tells you who's ahead.

Some good first moves:

| Roll | Play | Why |
| --- | --- | --- |
| 3 1 | 8/5 6/5 | Makes your 5 point |
| 4 2 | 8/4 6/4 | Makes your 4 point |
| 6 1 | 13/7 8/7 | Makes your 7 point |
| 5 3 | 8/3 6/3 | Makes your 3 point |
| 6 5 | 24/18 18/13 | Runs a back checker to safety |

For anything else, press h: Dot tells you what it would play in your
place. Using the hint a lot in your first games is a good way to learn.

## Your first turn, on the line

Say you start with a 3 and a 1. The dice show at the end of the line as
c and a. To play 8/5 6/5:

1. Press the routing key on point 8, the second cell after the first
   dots 7 8 marker. It blinks.
2. Press the routing key on point 5. One checker moves there and the
   3 goes from the dice.
3. Press the routing key on point 6, then on point 5. Point 5 now has
   your two checkers, dots 1 2.
4. Press dot 8. Dot plays, and a message says what it did and what
   you've rolled next.

Made a mistake? Dot 7 takes a move back, until you press dot 8.
