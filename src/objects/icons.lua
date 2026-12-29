-- 以中心为原点的 20 像素线条图标。
local g = love.graphics
local line, rect, circle = g.line, g.rectangle, g.circle
return {
    logo = function(size)
        local image = size <= 32 and isImage.dakumi_32 or isImage.dakumi
        local w, h = image:getDimensions()
        local scale = 20 / math.max(w,h)
        g.setColor(1,1,1,1)
        g.draw(image, 0, 0, 0, scale, scale, w/2, h/2)
    end,
    plus = function() line(-6,0,6,0) line(0,-6,0,6) end,
    minus = function() line(-6,0,6,0) end,
    right = function() line(-2,-5,3,0,-2,5) end,
    back = function() line(0,-6,-6,0,0,6) line(-6,0,7,0) end,
    close = function() line(-5,-5,5,5) line(5,-5,-5,5) end,
    search = function() circle('line',-2,-2,5.5) line(2,2,7,7) end,
    import = function() line(-8,2,-8,7,8,7,8,2) line(-4,-2,0,2,4,-2) line(0,2,0,-8) end,
    play = function() g.polygon('fill',-5,-7,7,0,-5,7) end,
    pause = function() rect('fill',-6,-7,4,14,1) rect('fill',2,-7,4,14,1) end,
    start = function() rect('fill',-7,-6,2,12) g.polygon('fill',6,-6,-3,0,6,6) end,
    screen = function() rect('line',-8,-7,16,12,2) line(-4,8,4,8) end,
    save = function()
        line(-7,7,-7,-7,4,-7,7,-4,7,7,-7,7)
        line(-4,7,-4,1,4,1,4,7) line(-3,-7,-3,-3,2,-3,2,-7)
    end,
    edit = function()
        line(-7,7,-6,3,5,-8,8,-5,-3,6,-7,7) line(2,-5,5,-2) line(1,7,8,7)
    end,
    folder = function() line(-8,-6,-2,-6,0,-4,8,-4,8,6,-8,6,-8,-6) end,
    refresh = function()
        g.arc('line','open',0,0,7,-0.3,4.9)
        line(-1,-4,3,-7,-1,-10)
    end,
    delete = function()
        line(-8,-5,8,-5) line(-3,-5,-2,-8,2,-8,3,-5)
        line(-6,-5,-5,7,5,7,6,-5) line(-2,-2,-2,4) line(2,-2,2,4)
    end,
    github = function() g.setColor(1,1,1) g.draw(isImage.github,-9,-9,0,18/isImage.github:getWidth(),18/isImage.github:getHeight()) end,
    book = function()
        line(0,7,-3,5,-9,5,-9,-7,-3,-7,0,-5,3,-7,9,-7,9,5,3,5,0,7,0,-5)
    end,
    music = function()
        line(-4,5,-4,-5,7,-8,7,2) circle('fill',-6,5,3) circle('fill',5,2,3)
    end,
    chart = function()
        line(-6,-8,2,-8,6,-4,6,8,-6,8,-6,-8) line(2,-8,2,-4,6,-4)
        line(-3,0,3,0) line(-3,4,2,4)
    end,
    layers = function()
        line(-9,-3,0,-8,9,-3,0,2,-9,-3) line(-9,1,0,6,9,1)
    end,
    track = function()
        rect('line',-8,-7,16,14,1) line(-3,-7,-3,7) line(3,-7,3,7)
    end,
    equalizer = function()
        for i, h in ipairs({3,6,9,4,7}) do line((i-3)*4,-h,(i-3)*4,h) end
    end,
    export = function() line(-1,-6,-7,-6,-7,7,6,7,6,1) line(0,0,8,-8,2,-8) line(8,-8,8,-2) end,
    preference = function()
        for i, x in ipairs({-3,4,-1}) do
            local y = (i-2)*6
            line(-8,y,x-2,y) circle('line',x,y,2) line(x+2,y,8,y)
        end
    end,
    settings = function()
        circle('line',0,0,6) circle('line',0,0,2)
        for i=1,8 do g.rotate(math.pi/4) line(0,6,0,9) end
    end,
    check = function() line(-6,0,-2,4,6,-5) end,
    grid = function()
        for i=-1,1,2 do
            for j=-1,1,2 do rect('line',i*4.5-3,j*4.5-3,6,6,1) end
        end
    end,
}
