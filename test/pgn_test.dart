import 'package:dartchess/dartchess.dart' hide File;
import 'package:test/test.dart';
import 'dart:io';

import 'pgn_fixtures.dart';

void main() {
  group('Pgn', () {
    test('make pgn', () {
      final root = PgnNode<PgnNodeData>();
      final e4 = PgnChildNode<PgnNodeData>(PgnNodeData(san: 'e4', nags: [7]));
      final e3 = PgnChildNode<PgnNodeData>(PgnNodeData(san: 'e3'));
      root.children.add(e4);
      root.children.add(e3);
      final e5 = PgnChildNode<PgnNodeData>(PgnNodeData(san: 'e5'));
      final e6 = PgnChildNode<PgnNodeData>(PgnNodeData(san: 'e6'));
      e4.children.add(e5);
      e4.children.add(e6);
      final nf3 = PgnChildNode<PgnNodeData>(PgnNodeData(san: 'Nf3', comments: ['a comment']));
      e6.children.add(nf3);
      final c4 = PgnChildNode<PgnNodeData>(PgnNodeData(san: 'c4'));
      e5.children.add(c4);

      expect(
        PgnGame(headers: const {}, moves: root, comments: const []).makePgn(),
        '1. e4 \$7 ( 1. e3 ) 1... e5 ( 1... e6 2. Nf3 { a comment } ) 2. c4 *\n',
      );
    });

    test('make pgn from empty game', () {
      final game = PgnGame<PgnNodeData>(headers: {}, moves: PgnNode(), comments: []);
      expect(game.makePgn(), '*\n');
    });

    test('parse headers', () {
      final game = PgnGame.parsePgn(
        [
          '[Black "black player"]',
          '[White " white  player   "]',
          '[Escaped "quote: \\", backslashes: \\\\\\\\, trailing text"]',
          '[Multiple "on"] [the "same line"]',
          '[Incomplete',
        ].join('\r\n'),
      );

      expect(game.headers['Black'], 'black player');
      expect(game.headers['White'], ' white  player   ');
      expect(game.headers['Escaped'], 'quote: ", backslashes: \\\\, trailing text');
      expect(game.headers['Multiple'], 'on');
      expect(game.headers['the'], 'same line');
      expect(game.headers['Result'], '*');
      expect(game.headers['Event'], '?');
    });

    test('parse empty pgn', () {
      final games = PgnGame.parseMultiGamePgn('');
      expect(games.length, 0);

      final game = PgnGame.parsePgn('');
      expect(game.headers, PgnGame.defaultHeaders());
      expect(game.moves.children.length, 0);
    });

    test('parse pgn roundtrip', () {
      const pgn = '1. e4 \ne5\nNf3 {foo\n  bar baz } 1-0';
      final game = PgnGame.parsePgn(pgn, initHeaders: PgnGame.emptyHeaders);

      expect(game.makePgn(), '[Result "1-0"]\n\n1. e4 e5 2. Nf3 { foo\n  bar baz } 1-0\n');
    });

    test('tricky tokens', () {
      final steps = PgnGame.parsePgn('O-O-O !! 0-0-0# ??').moves.mainline().toList();
      expect(steps[0].san, 'O-O-O');
      expect(steps[0].nags, [3]);
      expect(steps[1].san, 'O-O-O#');
      expect(steps[1].nags, [4]);
    });

    test('parse comment', () {
      expect(
        PgnComment.fromPgn('[%eval -0.42] suffix'),
        const PgnComment(text: 'suffix', eval: PgnEvaluation.pawns(pawns: -0.42)),
      );

      expect(
        PgnComment.fromPgn('[%eval -0.42]'),
        const PgnComment(eval: PgnEvaluation.pawns(pawns: -0.42)),
      );

      expect(
        PgnComment.fromPgn('prefix [%emt 1:02:03.4]'),
        const PgnComment(
          text: 'prefix',
          emt: Duration(hours: 1, minutes: 2, seconds: 3, milliseconds: 400),
        ),
      );

      expect(
        PgnComment.fromPgn('[%clk 00:02:05]'),
        const PgnComment(clock: Duration(minutes: 2, seconds: 5)),
      );

      expect(
        PgnComment.fromPgn('[%csl Ya1][%cal Ra1a1,Be1e2]commentary [%csl Gh8]'),
        const PgnComment(
          text: 'commentary',
          shapes: [
            PgnCommentShape(color: CommentShapeColor.yellow, from: Square.a1, to: Square.a1),
            PgnCommentShape(color: CommentShapeColor.red, from: Square.a1, to: Square.a1),
            PgnCommentShape(color: CommentShapeColor.blue, from: Square.e1, to: Square.e2),
            PgnCommentShape(color: CommentShapeColor.green, from: Square.h8, to: Square.h8),
          ],
        ),
      );

      expect(
        PgnComment.fromPgn('prefix [%eval .99,23]'),
        const PgnComment(text: 'prefix', eval: PgnEvaluation.pawns(pawns: 0.99, depth: 23)),
      );

      expect(
        PgnComment.fromPgn('[%eval #-3] suffix'),
        const PgnComment(text: 'suffix', eval: PgnEvaluation.mate(mate: -3)),
      );

      expect(
        PgnComment.fromPgn('[%csl Ga1]foo'),
        const PgnComment(
          text: 'foo',
          shapes: [PgnCommentShape(color: CommentShapeColor.green, from: Square.a1, to: Square.a1)],
        ),
      );

      expect(
        PgnComment.fromPgn('foo [%bar] [%csl Ga1] [%cal Ra1h1,Gb1b8] [%clk 3:25:45]').text,
        'foo',
      );
    });

    test('make comment', () {
      expect(
        const PgnComment(
          text: 'text',
          emt: Duration(hours: 1, minutes: 2, seconds: 3, milliseconds: 400),
          eval: PgnEvaluation.pawns(pawns: 10),
          clock: Duration(seconds: 1),
          shapes: [
            PgnCommentShape(color: CommentShapeColor.yellow, from: Square.a1, to: Square.a1),
            PgnCommentShape(color: CommentShapeColor.red, from: Square.a1, to: Square.b1),
            PgnCommentShape(color: CommentShapeColor.red, from: Square.a1, to: Square.c1),
          ],
        ).makeComment(),
        'text [%csl Ya1] [%cal Ra1b1,Ra1c1] [%eval 10.00] [%emt 1:02:03.4] [%clk 0:00:01]',
      );

      expect(
        const PgnComment(eval: PgnEvaluation.mate(mate: -4, depth: 5)).makeComment(),
        '[%eval #-4,5]',
      );
    });

    test('parse comment with unknown commands', () {
      expect(
        PgnComment.fromPgn('[%anno "Bobby", bobby] The London System'),
        const PgnComment(text: 'The London System', commands: ['[%anno "Bobby", bobby]']),
      );

      expect(
        PgnComment.fromPgn('Before [%anno "Mary"] [%clk 1:02:03] after [%timestamp 12]'),
        const PgnComment(
          text: 'Before   after',
          clock: Duration(hours: 1, minutes: 2, seconds: 3),
          commands: ['[%anno "Mary"]', '[%timestamp 12]'],
        ),
      );

      expect(PgnComment.fromPgn('[%evp 0,12,-5]'), const PgnComment(commands: ['[%evp 0,12,-5]']));

      // not an embedded command
      expect(
        PgnComment.fromPgn('See [book 3] and [%]'),
        const PgnComment(text: 'See [book 3] and [%]'),
      );
    });

    test('make comment keeps unknown commands', () {
      final comment = PgnComment.fromPgn('[%anno "Mary", mary] note [%eval 0.4]');
      expect(comment.makeComment(), 'note [%anno "Mary", mary] [%eval 0.40]');
    });

    test('roundtrip comment', () {
      final comments = [
        '[%csl[%eval 0.2] Ga1]',
        '[%c[%csl [%csl Ga1[%csl Ga1][%[%csl Ga1][%cal[%csl Ga1]Ra1]',
        '[%csl Ga1][%cal Ra1h1,Gb1b8] foo [%clk 3:ê5: [%eval 450752] [%evaÿTæ<92>ÿÿ^?,7]',
        '[%anno "Bobby", bobby] foo [%csl Ga1] [%unknown [%csl Gb2] x]',
        '[%anno [%anno "a"] b] [%csl  Ga1] [%clk 1:2] [%c]]',
      ];

      for (final str in comments) {
        final comment = PgnComment.fromPgn(str);
        final roundTripped = PgnComment.fromPgn(comment.makeComment());
        expect(comment, roundTripped);
      }
    });

    test('PgnComment implements hashCode/==', () {
      const comment = '[%csl Ga1][%cal Ra1h1,Gb1b8] foo [%clk 3:25:45]';
      expect(PgnComment.fromPgn(comment) == PgnComment.fromPgn(comment), true);
      expect(PgnComment.fromPgn(comment).hashCode, PgnComment.fromPgn(comment).hashCode);
    });

    test('PgnComment == distinguishes shapes content', () {
      const withShape = PgnComment(
        shapes: [PgnCommentShape(color: CommentShapeColor.green, from: Square.a1, to: Square.a1)],
      );
      const withDifferentShape = PgnComment(
        shapes: [PgnCommentShape(color: CommentShapeColor.red, from: Square.a1, to: Square.a1)],
      );
      const withoutShape = PgnComment();

      expect(withShape, withShape);
      expect(withShape, isNot(withDifferentShape));
      expect(withShape, isNot(withoutShape));
      expect(withoutShape, withoutShape);
    });

    test('PgnComment == is order-sensitive for shapes', () {
      const shapeA = PgnCommentShape(
        color: CommentShapeColor.green,
        from: Square.a1,
        to: Square.h1,
      );
      const shapeB = PgnCommentShape(color: CommentShapeColor.red, from: Square.b1, to: Square.b8);

      const ab = PgnComment(shapes: [shapeA, shapeB]);
      const ba = PgnComment(shapes: [shapeB, shapeA]);

      expect(ab, isNot(ba));
    });

    test('PgnComment hashCode consistent with ==', () {
      const shapeA = PgnCommentShape(
        color: CommentShapeColor.green,
        from: Square.a1,
        to: Square.h1,
      );
      const shapeB = PgnCommentShape(color: CommentShapeColor.red, from: Square.b1, to: Square.b8);

      const c1 = PgnComment(text: 'hello', shapes: [shapeA, shapeB]);
      const c2 = PgnComment(text: 'hello', shapes: [shapeA, shapeB]);
      expect(c1, c2);
      expect(c1.hashCode, c2.hashCode);

      // Can be used as a map key.
      final map = {c1: 42};
      expect(map[c2], 42);
    });

    group('Invalid Pgns', () {
      test('Pgn with only correct first move', () {
        final game = PgnGame.parsePgn('1. e4 ads');
        expect(game.moves.children.length, 1);
      });

      test('Wrong move in Sideline, Should Ignore it', () {
        final game = PgnGame.parsePgn('1. e4 c5 (1... adsd 2. Nc3) (1... d5 2. d3) 2. Nf3 d5');
        expect(game.moves.children[0].children.length, 3);
        expect(game.moves.children[0].children[1].data.san, 'Nc3');
      });
    });

    test('transform pgn', () {
      final game = PgnGame.parsePgn('1. a4 ( 1. b4 b5 -- ) 1... a5');
      final PgnNode<PgnNodeWithFen> res = game.moves.transform<PgnNodeWithFen, Position>(
        PgnGame.startingPosition(game.headers),
        (pos, data, _) {
          final move = pos.parseSan(data.san);
          if (move != null) {
            final pos2 = pos.play(move);
            return (
              pos2,
              PgnNodeWithFen(
                fen: pos2.fen,
                san: data.san,
                startingComments: data.startingComments,
                comments: data.comments,
                nags: data.nags,
              ),
            );
          }
          return null;
        },
      );

      expect(res.children[0].data.fen, 'rnbqkbnr/pppppppp/8/8/P7/8/1PPPPPPP/RNBQKBNR b KQkq - 0 1');
      expect(
        res.children[0].children[0].data.fen,
        'rnbqkbnr/1ppppppp/8/p7/P7/8/1PPPPPPP/RNBQKBNR w KQkq - 0 2',
      );
      expect(
        res.children[1].data.fen,
        'rnbqkbnr/pppppppp/8/8/1P6/8/P1PPPPPP/RNBQKBNR b KQkq - 0 1',
      );
      expect(
        res.children[1].children[0].data.fen,
        'rnbqkbnr/p1pppppp/8/1p6/1P6/8/P1PPPPPP/RNBQKBNR w KQkq - 0 2',
      );
    });

    test('parse 8000 consecutive comments and subsequent moves on one line', () {
      final comments = List.generate(8000, (i) => 'comment $i');
      final line = comments.map((comment) => '{$comment}').join(' ');
      final game = PgnGame.parsePgn('1. e4 $line e5 2. Nf3 *');
      final moves = game.moves.mainline().toList();

      expect(moves.first.comments, comments);
      expect(moves.map((move) => move.san).toList(), ['e4', 'e5', 'Nf3']);
    });

    test('parse adjacent comments including an empty comment before the first move', () {
      final game = PgnGame.parsePgn('{first}{}{last}1. e4 *');

      expect(game.comments, ['first', '', 'last']);
      expect(game.moves.mainline().single.san, 'e4');
    });

    test('resume parsing adjacent comments and moves after a multiline comment', () {
      final game = PgnGame.parsePgn('1. e4 { first\nsecond }{third}e5 *');
      final moves = game.moves.mainline().toList();

      expect(moves.first.comments, ['first\nsecond', 'third']);
      expect(moves[1].san, 'e5');
    });

    test('keep starting and move comments inside a variation', () {
      final game = PgnGame.parsePgn('1. e4 ({alternative} 1. d4 {one}{two} d5) e5 *');
      final variation = game.moves.children[1];

      expect(variation.data.san, 'd4');
      expect(variation.data.startingComments, ['alternative']);
      expect(variation.data.comments, ['one', 'two']);
      expect(variation.children.single.data.san, 'd5');
      expect(game.moves.mainline().map((move) => move.san).toList(), ['e4', 'e5']);
    });

    test('keep an unclosed comment through the end of input', () {
      final game = PgnGame.parsePgn('1. e4 {closed}{ unfinished\ne5 *');

      expect(game.moves.mainline().single.comments, ['closed', 'unfinished\ne5 *']);
    });

    test('Parse initial game comments', () {
      final String data = File('./data/wcc_2023.pgn').readAsStringSync();
      final game = PgnGame.parsePgn(data);
      expect(game.comments, [
        '''
The initial game of a World Championship match is always a bit specific. Both players have come there very well prepared, but they know little about the opponent's preparation. Is the opponent willing to enter a theoretical debate, repeating the same openings again or again, or is he going to vary them, coming with many surprising lines for one or two games? In the initial games
the players are also trying to learn as much as possible about the opponent's preparation, while trying not to reveal much about their own. It makes sense to surprise the opponent, but one should not take too many risks, as a loss in a relatively short match might cause a player big problems.''',
      ]);
    });

    test('pgn file - WCC 2023', () {
      final String data = File('./data/wcc_2023.pgn').readAsStringSync();
      final List<PgnGame<PgnNodeData>> games = PgnGame.parseMultiGamePgn(data);
      expect(games.length, 3);
    });

    /// Test for scenario where
    /// a. '{' is the last character on a line
    /// b. a '}' character appears somewhere before the '{' on that same line
    /// (line 22 of wcc_2023_eolcomment.pgn)
    ///
    /// This tests a fix which avoids an infinite loop in the described scenario.
    test('Parse initial game comments - comment before newline', () {
      final String data = File('./data/wcc_2023_eolcomment.pgn').readAsStringSync();
      final game = PgnGame.parsePgn(data);
      expect(game.comments, [
        '''
The initial game of a World Championship match is always a bit specific. Both players have come there very well prepared, but they know little about the opponent's preparation. Is the opponent willing to enter a theoretical debate, repeating the same openings again or again, or is he going to vary them, coming with many surprising lines for one or two games? In the initial games
the players are also trying to learn as much as possible about the opponent's preparation, while trying not to reveal much about their own. It makes sense to surprise the opponent, but one should not take too many risks, as a loss in a relatively short match might cause a player big problems.''',
      ]);
    });

    /// Test for scenario where
    /// a. '{' is the last character on a line
    /// b. a '}' character appears somewhere before the '{' on that same line
    /// (line 22 of wcc_2023_eolcomment.pgn)
    ///
    /// This tests a fix which avoids an infinite loop in the described scenario.
    test('pgn file - WCC 2023 - comment before newline', () {
      final String data = File('./data/wcc_2023_eolcomment.pgn').readAsStringSync();
      final List<PgnGame<PgnNodeData>> games = PgnGame.parseMultiGamePgn(data);
      expect(games.length, 3);
    });

    test('pgn file - kasparov-deep-blue-1997', () {
      final String data = File('./data/kasparov-deep-blue-1997.pgn').readAsStringSync();
      final List<PgnGame<PgnNodeData>> games = PgnGame.parseMultiGamePgn(data);
      expect(games.length, 6);
    });

    test('pgn file - specify empty headers', () {
      final String data = File('./data/kasparov-deep-blue-1997.pgn').readAsStringSync();
      final List<PgnGame<PgnNodeData>> games = PgnGame.parseMultiGamePgn(
        data,
        initHeaders: () => {},
      );
      expect(games.length, 6);
    });

    test('pgn file - leading-whitespace', () {
      final String data = File('./data/leading-whitespace.pgn').readAsStringSync();
      final List<PgnGame<PgnNodeData>> games = PgnGame.parseMultiGamePgn(data);
      expect(games[0].moves.mainline().map((move) => move.san).toList(), [
        'e4',
        'e5',
        'Nf3',
        'Nc6',
        'Bb5',
      ]);
      expect(games[2].moves.mainline().map((move) => move.san).toList(), [
        'e4',
        'e5',
        'Nf3',
        'Nc6',
        'Bb5',
        'e4',
        'e5',
        'Nf3',
        'Nc6',
        'Bb5',
      ]);
      expect(games.length, 3);
    });

    test('pgn file - headers-and-moves-on-the-same-line', () {
      final String data = File('./data/headers-and-moves-on-the-same-line.pgn').readAsStringSync();
      final List<PgnGame<PgnNodeData>> games = PgnGame.parseMultiGamePgn(data);
      expect(games[0].headers['Variant'], 'Antichess');
      expect(games[1].moves.mainline().map((move) => move.san).toList(), [
        'e3',
        'e6',
        'b4',
        'Bxb4',
        'Qg4',
      ]);
      expect(games.length, 3);
    });

    test('pgn file - pathological-headers', () {
      final String data = File('./data/pathological-headers.pgn').readAsStringSync();
      final List<PgnGame<PgnNodeData>> games = PgnGame.parseMultiGamePgn(data);
      expect(games[0].headers['A'], 'b"');
      expect(games[0].headers['B'], 'b"');
      expect(games[0].headers['C'], 'A]]');
      expect(games[0].headers['D'], 'A]][');
      expect(games[0].headers['E'], '"A]]["');
      expect(games[0].headers['F'], '"A]]["\\');
      expect(games[0].headers['G'], '"]');
      expect(games.length, 1);
    });

    test('parseMultiGameLazy - parses headers without moves', () {
      final String data = File('./data/kasparov-deep-blue-1997.pgn').readAsStringSync();
      final List<PgnLazyGame> lazyGames = PgnGame.parseMultiGameLazy(data);

      expect(lazyGames.length, 6);

      // Verify headers were extracted
      expect(lazyGames[0].headers['Event'], 'IBM Man-Machine, New York USA');
      expect(lazyGames[0].headers['White'], 'Garry Kasparov');
      expect(lazyGames[0].headers['Black'], 'Deep Blue (Computer)');
    });

    test('parseMultiGameLazy - toPgnGame parses move tree on-demand', () {
      final String data = File('./data/kasparov-deep-blue-1997.pgn').readAsStringSync();
      final List<PgnLazyGame> lazyGames = PgnGame.parseMultiGameLazy(data);

      // Convert the first lazy game to a full PgnGame
      final fullGame = lazyGames[0].toPgnGame();

      // Verify moves were successfully built
      expect(fullGame.headers['White'], 'Garry Kasparov');
      final moves = fullGame.moves.mainline().toList();
      expect(moves.first.san, 'Nf3');
    });

    test('crazyhouse from prod', () {
      final game = PgnGame.parsePgn(PgnFixtures.crazyhouseFromProd);
      expect(game.moves.mainline().length, 49);
    });

    test('from chessgames with escape char', () {
      final game = PgnGame.parsePgn(PgnFixtures.fromChessgamesWithEscapeChar);
      expect(game.moves.mainline().length, 106);
    });

    test('from chessgames weird comments', () {
      final game = PgnGame.parsePgn(PgnFixtures.chessgamesWeirdComments);
      expect(game.moves.mainline().length, 47);
    });

    test('with nag', () {
      final game = PgnGame.parsePgn(PgnFixtures.withNag);
      expect(game.moves.mainline().length, 45);
    });

    test('from TCEC with engine output', () {
      final game = PgnGame.parsePgn(PgnFixtures.fromTcecWithEngineOutput);
      expect(game.moves.mainline().length, 165);
    });

    test('handwritten', () {
      final game = PgnGame.parsePgn(PgnFixtures.handwritten);
      expect(game.moves.mainline().length, 139);
    });

    test('from lichess API moves', () {
      final game = PgnGame.parsePgn(PgnFixtures.fromLichessApiMoves);
      expect(game.moves.mainline().length, 89);
    });

    test('from smartChess', () {
      final game = PgnGame.parsePgn(PgnFixtures.bySmartChess);
      expect(game.moves.mainline().length, 65);
    });

    test('game from crafty', () {
      final game = PgnGame.parsePgn(PgnFixtures.fromCrafty);
      expect(game.moves.mainline().length, 68);
    });
  });
}

class PgnNodeWithFen extends PgnNodeData {
  final String fen;
  PgnNodeWithFen({
    required this.fen,
    required super.san,
    super.startingComments,
    super.comments,
    super.nags,
  });
}
