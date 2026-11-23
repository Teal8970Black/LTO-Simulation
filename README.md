# LTO Simulation

A driving simulator built with Flutter and Flame Engine that teaches Philippine LTO road rules through gameplay.

## Features
- Traffic lights
- NPC vehicles
- Road signs
- Intersections
- Driving tests
- Rule violations system

## Built With
- Flutter
- Flame Engine
- Tiled Map Editor

## Tiled Conversion Explained
    final String tmxString = await rootBundle.loadString(
      'assets/tiles/city_map.tmx',
    );//The .tmx file is an XML-based map format and flutter loads that text asset from asset and reads it as text (loadString)

    final XmlDocument document = XmlDocument.parse(tmxString); //this converts the text into an XML Document that drt can inspect
    final XmlElement mapElement = document.findElements('map').first; //finds the map element inside the XML docu
    
    //this retrieves the map dimensions, finding width and height from the tiled map
    mapCols = int.parse(mapElement.getAttribute('width')!);
    mapRows = int.parse(mapElement.getAttribute('height')!);

    //creates the 2D array. 
    //It will initially fills every cell with grass. Then, later will be repalcing with actual tiles.
    worldGrid = List.generate(
      mapRows,
      (_) => List.filled(mapCols, TileType.grass),
    );

    //These finds the first layer and it's data element
    final XmlElement layerElement = mapElement.findElements('layer').first;
    final XmlElement dataElement = layerElement.findElements('data').first;

    // Tiled can store tile information using CSV format shown in the .tmx file
    // Each number represents a tile ID, also called a GID (Global Tile Id) hence calling the variable gids
    // The code then converts this CSV string into a list of integers on the line 163-166
    final String csvText = dataElement.innerText.trim(); //first trimming it
    final List<int> gids = csvText
        .split(',') //then separates the numbers with comma
        .map((s) => int.tryParse(s.trim()) ?? 0) //removes unnecessary spaces, and converts text into integers (uses 0 if conversion fails)
        .toList();

    // Then it will convert the GIDs into TileTypes using this nested loop
    // outer loop goes through every row, and inner loop goes through each cols
    for (int r = 0; r < mapRows; r++) {
      for (int c = 0; c < mapCols; c++) {
        final int index = r * mapCols + c;
        //this formula is genarated by AI becaue Tiled's CSV data is stroed as a single flattened list even though the map is organized into rows and columns
        // r * mapCols skips the full rows above
        // so if you have 4 columns and 3 rows, and you want to find the tile at row 2, col 1, you use r * mapCols
        // 2 * 4 = 8  tiles skipped...
        // then to find the right tile you add the column(s) to go to that tile, so 8 + c or 8 * 1 is 9
        // so worldGrid[2][1] grabs gids[9]



        if (index < gids.length) {
          final int fullGid = gids[index];
          final bool isRotated90 = (fullGid & 0x20000000) != 0; 
          final int rawGid = fullGid & 0x1FFFFFFF;
          //Tiled uses certain bits in a GID to store transformation information such as flipping or rotating tiles
          //In line 184 The & (bitwise AND) checks if the "rotated 90 degrees" switch is turned on
          //And in line 185 it removes the transformation flags to get the underlying tile ID.
          
          
          TileType type = _mapTileGidToType(rawGid);
          if (isRotated90 && type == TileType.crosswalkV) {
            type = TileType.crosswalkH;
          }
          worldGrid[r][c] = type;
          // lines 191-195 converts the tile ID into the game's TileType
        }
      }
    }

# Auto placed buildings and trees function explained.

• final rand = Random(42) creates a random number generator with a fixed seed.
• A fixed seed means the same sequence of random numbers is geenrated each time, assuming  the same cells are made in the same order..
• The loop checks the map at intervals of 7 tiles. Before placing an object, it checks whether a 5x5 area around the candidate position contains only grass. If the area isn't completely grass, it skips that location.
• Then final int roll = rand.nextInt(12); generates a number from 0-11. Depending on the result the game chooses which object to place. The remaining values select a specific structure.

# Auto placed traffic lights function explained.

• it checks neighboring cells to determine the road orientation. If it finds the appropriate arrangement, it creates a traffic light
• The isHorizontalRoad property is later use to determine which traffic signal should be active.
• This code places and displays traffic light. It dos not yet implement the complete driving rules for stopping at red lights, yielding or crossing intersections.

# _bakeWorldTexture explained.
Purpose: Boosts performance to a smooth 60 FPS by painting the entire city ground once instead of redrawing 14,400 tiles every single frame.
Purpose: Instead of drawing thousand of individual ground tiles every frame, the game can use one pre-generated texture and transform it to create the perspective effect.

• the word bake generally means preparing or generating something in advance so it doesn't need to be recreated repaetedly during gameplay.
• The function creates a large image containing the entire ground map.
• The code final recorder = ui.PictureRecorder(); PictureRecorder() records drawing operations and final canvas = Canvas(recorder); Canvas is where you draw shapes, images, and other graphics.

• Then the code loops through every tile using the nested loop shown. For every loop it calculates the tile's texture position using the variable textTileSize (32). Then it stores the location using the code final TileType tile = worldGrid[r][c]. After that, it checks what type of tile is being drawn by using the switch statement. It then draws the appropriate color and markings.
• The alt variable alternates the grass color to give it a subtle tiled appearance (not plain color :/ Will fix later)

• Then, at the very bottom of the function lays the code to convert all of the recorded drawing into a single image. Then that image is stored in _worldTexture.

    final picture = recorder.endRecording();
    _worldTexture = await picture.toImage(
      (mapCols * texTileSize).toInt(),
      (mapRows * texTileSize).toInt(),
    );


# _bakeMiniMap explanation
• This creates a smaller representation of the map
• It uses another PictureRecorder and Canvas

    final double cellW = miniMapSize / mapCols;
    final double cellH = miniMapSize / mapRows;
• These calculates how large each cell should be on the minimap.
• The code then dras non-grass tiles. It also draws buildings as small orange squares.
• Then at the bottom _miniMapPicture = recorder.endRecording() is now prepared for display 


# getTileAtWorld() Explanation
• the formula:
    final int col = (wx / tileSize).floor();
    final int row = (wy / tileSize).floor();
  determines which tile the player is currently standing on.
  Suppose:
    wx = 150;
    wy = 200;
    tileSize = 64;

    then:
      column = [150/64] = 2
      row = [200/64] = 3

    the functtion returns:
      worldGrid[3][2]

# dt (delta time) Explained
• dt generally means the amount of time that has passed since the previous update.

Importance:
• Imagine a car accelerates by 10 units every update.
• A computer running at 30 FPS and another running at 120 FPS would produce different acceleration if you didn't account for elapsed time.

• the code final double safeDt = dt.clamp(0.0, 0.05) restricts delta time to a maximum of 0.05 seconds. The purpose is to prevent unusually large time intervals from causing sudden jumps in movement.


• the code:
    _signalTimer += safeDt;
    _npcManager.update(
      safeDt,
      getTileAtWorld: getTileAtWorld,
      signalTimer: _signalTimer,
    );
  adds the safeDt to the _signal timer as well. So the timer increases as the game runs.
  The NP manager also recieves the elapse time, the function that checks the tile at a particular position, abd the current signal timer. Same goes for the car


# Rendering Section for the game (Explanation).
• The function uses:
    final width = findGame()!.size.x;
    final height = findGame()!.size.y;
findGame() retrieves the Flame game instance that owns that component. It gets the width and hieght of the game screen.

• WE use this because the game uses calculations based on screen dimensions rather than hardcoded positions.
    For Example:
        drawSky(canvas, width, height);
    This allows the sky to adjust to the actual dimensions of the game screen.

• The first function has an order of rendering:
    1. Sky - the background
    2. Ground - roads, grass, sidewalks, and crosswalks.
    3. World objects - Buildings, trees, pedestrians, traffic lights.
    4. Player - The car
    5. HUD - Speedometer and gear indicator
    6. Minimap - Small Overvie of the whole map
** Note that the Order matters Because objects drawn later can appear on top of objects drawn earlier. For example if you draw the sky after the ground, the skye could cover the ground. This is called drawing order or "Layering".





# MOST IMPORTANT FEATURE (made with AI)
# drawTexturedMode7Ground (Detailed Explaination) Part 1.
• This is the function that is responsible for creating the psuedo-3D perspective road illusion out of a flat 2D map image, and the moost complicated rendering function.
• The game uses smething called Mode 7. Mode 7 is a rendering tehcnique that created the illusion of a 3d road using 2d graphics. The game impelement the similar idea.

• First, the creation of the Horizon. the function drawSky draws a blue rectable repesenting the sky. The horizon variable is 0.44 meaning the sky occupies approximately 44% of the screen height.

• Second, the ground
   - The first major component if (_worldTexture == null) return This stops the function if the ground texture hasn't been generated. This prevents the game from trying to draw an image that hasn't been generated yet.

   - Next is the code:
        final double horizonY = height * horizon; 
        final double groundHeight = height - horizonY;
    This calculate the screen position of the horizon where the sky ends
    And calculate the remaining screen height for ground area.

   - Then this code:
        const double camFollowDist = 36.0;
        final double camX = playerCar.x - cos(playerCar.angle) * camFollowDist;
        final double camY = playerCar.y - sin(playerCar.angle) * camFollowDist;
    It calculates the virtual camera's positon. The camera follows behind the player. it's not the actual car's position. The camera position is calculated using the car's direction and a fixed following distance.
    The camera position changes according o the player's positon and direction.
    
   - We calculate the perspective:
        final double cosA = cos(playerCar.angle);
        final double sinA = sin(playerCar.angle);
    These help determine the camera's orientation.

   - We use a texture conversion:
        const double worldToTex = texTileSize / tileSize;
    This is necessary because the actual game world uses 64-unit tiles, but the generated texture uses 32-pixel tiles.
    The game needs to convert world coordinates into texture corrdinates.
        For Example:
            World position: 128
            Texture position: 64
        The coversion makes sure the correct part of the texture is displayed.

   - Then we created strips:
        const int strips = 160;
    We use this because the ground is divided into 160 horizontal strips. Each strip represents a small section of the ground at a different distance from the camera. The game calculates the texture coordinates for each strip, then maps the corresponding part of the world texture onto the screen.
    The further away a section is, the smaller it appears. This is what creates the illusion of depth.

   - Next is stepY:
        final double stepY = groundHeight / strips;
    this calculates the height of each strip on the screen.
        For Example:
            if the ground occupies 403 pixels:
            stepY = 403/160
            stepY = 2.52
        Each strip occupies apporixmately 2.52 screen pixels vertically.

   - Connected to that is this code:
        final Float32List positions = Float32List(strips * 4 * 2);
        final Float32List texCoords = Float32List(strips * 4 * 2);
        final Uint16List indices = Uint16List(strips * 6);
    This is a specialized list that stores 32-bit floating-point numbers.
    Unlike a regular Dart list, it is designed for efficiently stroing numerical data in a format useful for grapgics operations.
    The code uses 2 vaiables:
        positions stores where vertices should appear on the screen. (Where should I draw?)
        textCoords stores which locations on the world texture should be used. (Which part of the image should I Diplay?)
    indices is another variable which stores how the vertices should be connected to from triangles. (Which points should be connected?)

    Why we multiply these numbers? (strips * 4 * 2)
    Let's break it down:
        1. 160 = Number of strips
        2. 4 = Each strip has four corners (vertices)
        3. 2 = Each vertex has an X and Y coordinate
    Therefore: 160 x 4 x 2 = 1200
    Both Positions and textCoords needs 1,280 numerical values.

    For indices: strips * 6
        Each rectangle strip is divided into two triangles. Each triangle needs 3 indices.
            2x3 = 6
        therefore:
            160 x 6 = 960
        That's where the 960 indices come from.


# drawTexturedMode7Ground (Detailed Explaination) Part 2.
• Continuation of the psuedo-3d ground
   - Understanding the for loop:
        for (int r = 0; r < strips; r++)
    This repeats the process 160 times, once for each horizontal strip.
    Inside the loop:
        final double sy0 = r * stepY + 1.0;
        final double sy1 = (r + 1) * stepY + 1.0;
    these calculate the top and bottom screen positions of the current strip.
        For Example:
            sy0 = Starting vertical position.
            sy1 = Ending vertical positon

   - Next we use this code to calculate the distance represented by the top and bottom of the strip:
        final double dist0 = (cameraHeight * focalLength) / sy0;
        final double dist1 = (cameraHeight * focalLength) / sy1;
    This uses perspective projection. The closer something is to the bottom of the screen, the closer it generally represent something in the game world.

   - After that we calculate the perspective scale at each edge using:
        final double scale0 = dist0 / focalLength;
        final double scale1 = dist1 / focalLength;
    
   - The next 4 variables:
        final double leftOff0 = -halfWidth * scale0;
        final double rightOff0 = halfWidth * scale0;
        final double leftOff1 = -halfWidth * scale1;
        final double rightOff1 = halfWidth * scale1;
    These determine the left and right horizontal offsets at the two distances.
    Because the game needs to calculat which part of the world is visible on the left and right sides of the screen.

   - Next is the Texture coordinates:
        final double tlX = (camX + dist0 * cosA - leftOff0 * sinA) * worldToTex;
        final double tlY = (camY + dist0 * sinA + leftOff0 * cosA) * worldToTex;
        final double trX = (camX + dist0 * cosA - rightOff0 * sinA) * worldToTex;
        final double trY = (camY + dist0 * sinA + rightOff0 * cosA) * worldToTex;

        final double blX = (camX + dist1 * cosA - leftOff1 * sinA) * worldToTex;
        final double blY = (camY + dist1 * sinA + leftOff1 * cosA) * worldToTex;
        final double brX = (camX + dist1 * cosA - rightOff1 * sinA) * worldToTex;
        final double brY = (camY + dist1 * sinA + rightOff1 * cosA) * worldToTex;
    These Represents the four corners of he texture region:
        tl = Top-left
        tr = Top-right
        bl = Bottom-left
        br = Bottom-right
    Each corner has an X and Y coordinate.
        For example:
            final double tlX = (camX + dist0 * cosA - leftOff0 * sinA) * worldToTex;
        This calculates the horizontal texture coordinate for the top-left corner of the strip.
    The formula comibes camera position, distance from the camera, camera direction, horizontal offset, and world-to-texture conversion

    The important thing is understanding that thes coordinates tell the renderer which part of your original 2D map texture belongs in each strip.

   - Filling the positions array:
        final double y0 = horizonY + sy0;
        final double y1 = horizonY + sy1;
    These calculate the actual screen positions.

   - The Following lines of codes:
        positions[posIdx++] = 0;
        positions[posIdx++] = y0;
        positions[posIdx++] = width;
        positions[posIdx++] = y0;
        positions[posIdx++] = width;
        positions[posIdx++] = y1;
        positions[posIdx++] = 0;
        positions[posIdx++] = y1;
    basically storing 4 corners of a rectangle
    One horizontal strip:
        0,y0                                width,y0
          _____________________________________
         |                                     |
         |                                     |
         |                                     |
         |_____________________________________|
        0,y1                                 width,y1
    The posIdx++ means store the value at the current index, and increase the index by 1.
        positions[posIdx++] = 0; 
    and 
        positions[posIdx] = 0;
        posIdx++
    are the same. This allows the code to fill the array sequentially without manually specifying every index.

   - Filling the texture coordinates:
        texCoords[texIdx++] = tlX;
        texCoords[texIdx++] = tlY;
        texCoords[texIdx++] = trX;
        texCoords[texIdx++] = trY;
        texCoords[texIdx++] = brX;
        texCoords[texIdx++] = brY;
        texCoords[texIdx++] = blX;
        texCoords[texIdx++] = blY;
    This stores the textue coordinates of the four corners.
    There is also an order... Top-letf -> Top-right -> Bottom-right -> Bottom-left
    **T his matches the order of the screen vertices.
    The renderer Uses these coordinates to stretch the correct section of the map texture across the rectangle.

   - Connecting the vertices:
        indices[idxOffset++] = vertBase;
        indices[idxOffset++] = vertBase + 1;
        indices[idxOffset++] = vertBase + 2;
        indices[idxOffset++] = vertBase;
        indices[idxOffset++] = vertBase + 2;
        indices[idxOffset++] = vertBase + 3;
        vertBase += 4;
    **Note that each strip has 4 vertices.
    But grapghics rendering often uses triangles rather than rectangles.
    So the code dviides each rectangle into 2 triangles. The division diagonally cuts the rectangle from the top-left corner through bottome-right corner.
    
    the first triangle uses:
        vertBase
        vertBase + 1
        vertBase + 2
    the second triangle uses:
        vertBase
        vertBase + 2
        vertBase + 3
    after that:
        vertBase += 4
    The next strip will use the next four vertices.

• Creating the Actual Vertices:
   - After the loop finishes:
        final vertices = ui.Vertices.raw(
        ui.VertexMode.triangles,
        positions,
        textureCoordinates: texCoords,
        indices: indices,
        );
    This creates a graphic object containing all the triangles.
    in simpler terms, your telling Flutter:
        "Here are my screen position, here are ny texture coordinates, and here is jhow I want the points connected."
    
   - Next:
        final paint = Paint()
        ..shader = ImageShader(
            _worldTexture!,
            TileMode.clamp,
            TileMode.clamp,
            Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
            filterQuality: FilterQuality.medium,
        );
    This creates a paint object using an ImageShader.
    An ImageShader uses an image as a texture when drawing.

    Here, the image is _WorldTexture!
    That is the large ground texture that was generated earlier.

    TileMode.clamp controsl what happens when texture coordinates go outside the image boundaries. It extends the edge pixels rather than repeating the image.

    Float64List.fromList supplies a transformation matrix for the shader. Here, it's an identity matrix, meaning it doesn't apply additional tranformation.

    filterQuality: FilterQuality.medium conrols image filtering quality when scaling.

    Finally:
        canvas.drawVertices(vertices, BlendMode.srcOver, paint);
    This draws the texured tringles onto the canvas.
    Showcasing the entire psuedo-3d ground rendering proess!
    (┬┬﹏┬┬) இ௰இ /(ㄒoㄒ)/~~


# drawWorldObjects25d() Explenation
• 







