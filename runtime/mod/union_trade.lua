-- The host records the decision. The guest saves the outgoing Pokemon in
-- escrow before acknowledging readiness. A later room can finish the exchange
-- using the original save's receipt, even with the seats reversed.
local Client=require("src.online.Client")
local Union=require("src.core.game3.link.union_room")
local Player=require("src.core.game3.player")
local Hud=require("src.ui.game3.hud")
local Stack=require("src.ui.game3.stack")
local layer="kanto_private_trade"
local function hash(text)
  return love.data.encode("string","hex",love.data.hash("sha256",text))
end

return function(Offer,draw,Match,Walk,Rewards,Trainers)
  return function(game,s)
    local session=game.session
    local md,party=session.modData,session.party
    local host,motion=s.choice==1,s.motion
    local count,seen,recent=0,{},{}
    local t={party=party,host=host}
    local tx
    local function send(op,id,data)
      if not s.lost then
        Client.sendRaw({type="kanto_trade",trade={op=op,id=id,data=data or ""}})
      end
    end
    local function show(stage,cursor)
      game.input:reset()
      if stage=="walking" and host and t.journey then Stack.pop(layer)
      elseif not Stack.has(layer) then Stack.push(layer,t,{isMenu=true}) end
      if Stack.has(layer) and Stack.top().mod==t then
        Stack.top().hideBelow=not (stage=="walking" and t.journey and not host)
      end
      t.stage,t.cursor,t.error=stage,cursor or 1,nil
      t.since=love.timer.getTime()
    end
    local function endActivity()
      t.fieldViewOptions,t.handleInput=nil,nil
      if t.match then t.match.close();t.match=nil end
      if t.walk and t.walk.close then t.walk.close() end
      t.challenge,t.adventure,t.walk,t.walkTx,t.journey,t.friendlyFire=nil,nil,nil,nil,nil,nil
    end
    function t.close()
      endActivity()
      Stack.pop(layer)
      game.input:reset()
      t.stage,t.mine,t.theirs,tx=nil,nil,nil,nil
      Union.partnerId=nil
    end
    local function notice(message,detail)
      if motion.away then
        detail="Continue on your own in the field."
        if message=="Walk ended." then message="Adventure ended." end
      end
      endActivity()
      t.message,t.detail=message,detail
      tx=nil
      show("notice")
    end
    local function resumeWalk(message)
      if t.match then t.match.close();t.match=nil end
      tx,t.walkTx,t.challenge=t.walkTx,nil,nil
      t.scene=nil
      t.walk.approach,t.walk.initiator=nil,nil
      t.walk.resume(message)
      t.fieldViewOptions,t.handleInput=t.walk.fieldViewOptions,t.walk.handleInput
      show("walking")
    end
    local function cancel(why)
      if tx then send("cancel",tx.id) end
      if t.walkTx then return resumeWalk(why or "Battle cancelled.") end
      if t.adventure then notice(why or "Invitation cancelled.","You stayed in the Union Room.")
      elseif t.challenge then notice(why or "Battle cancelled.","Your party is unchanged.")
      else notice(why or "Trade cancelled.","No Pokemon were exchanged.") end
    end

    local function settleBattle(title)
      local record=Rewards.record(t.match,tx.id,session)
      if t.journey then
        local walk=t.walk
        record.journey=true
        record.pair=walk.trainer and walk.trainer.pair
        record.tower=walk.trainer and walk.trainer.tower
        if host then
          local match=t.match
          local result=record.win and "win" or not record.trainer and match.reason=="forfeit" and "run" or "lose"
          for _,row in ipairs(record.foes) do if row.ball and result=="win" then result="catch" end end
          local foe=match.state.opponents[1]
          local actor=match.state.world.actors[3]
          if walk.pending.foe.roamer then
            foe.hp=math.ceil(actor.hp*foe.fieldMaxHp/foe.maxHp)
            foe.status=Trainers.formation.conditions.fieldStatus(actor)
            foe.sleep=foe.status=="SLP" and math.max(1,math.ceil(actor.sleep)) or 0
          end
          walk.result,walk.foe=result,foe
        end
      end
      -- Keep the agreed scene underneath reward, move and evolution UI.
      -- Stop publishing controls immediately, even if a partner reads slowly.
      t.match.stop()
      t.challenge=nil
      tx.proof,tx.title=record.proof,title
      show("rewards")
      Rewards.start(game,record,t.fieldViewOptions,function()
        if not record.journey and record.trainer and record.win then
          Trainers.retire(t.walk,record.trainer)
        end
        send("settled",tx.id,record.proof)
        show("settled")
      end)
    end

    -- Retry only the disk write, never the swap. Never publish a decision
    -- or acknowledge a trade until the active story slot has been written.
    local function persist(after)
      local ok,written=pcall(game.saveGame,game)
      if ok and written==true then
        t.retry=nil
        after()
      else
        t.retry=after
        show("retry")
      end
    end
    local function finish()
      notice("Trade complete!","Received "..t.received..". Game saved.")
    end
    local function lost()
      if t.retry then return end
      if t.adventure then
        notice("Your friend disconnected.","Walk ended. Leave by the south door.")
      elseif t.challenge or t.stage=="rules" then
        notice("Your friend disconnected.","Battle cancelled. Party unchanged.")
      elseif md.kantoPendingTrade then
        notice("Trade pending.","Rejoin the same trainer to finish.")
      elseif t.stage=="recover" then
        notice("Your friend disconnected.","Rejoin to check the trade.")
      elseif t.stage=="receipt" then
        notice("Your trade was saved.","Rejoin if your friend needs to finish.")
      elseif tx or t.stage=="talk" then
        notice("Your friend disconnected.","No Pokemon were exchanged.")
      end
    end

    function t.talk(name,index)
      if t.stage then return end
      Union.toMain()
      Union.partnerId=index
      t.name,t.index=name,index
      show("talk")
    end
    local function invite(challenge)
      if md.kantoPendingTrade then return notice("Trade pending.","Rejoin your original trading partner.") end
      count=count+1
      tx={id=hash(motion.seed..":"..count)}
      t.challenge=challenge
      tx.rules=t.adventure and (t.friendlyFire and "1" or "0") or challenge and t.rules or nil
      send(t.journey and "journey" or t.adventure and "walk" or challenge and "challenge" or "invite",tx.id,tx.rules)
      show("invite")
    end
    local function startWalk(mask)
      t.walk=Walk(game,s.choice,tx.id,t.name,motion,mask)
      t.walk.friendlyFire=tx.rules=="1"
      t.fieldViewOptions,t.handleInput=t.walk.fieldViewOptions,t.walk.handleInput
      show("walking")
      if t.walk.depart then t.walk.depart() end
    end
    local function shareTeam()
      local ok,text=pcall(Match.pack,session,t.walk)
      if not ok then return cancel("Check your party.") end
      tx.team=text
      send("team",tx.id,text)
      show("sync")
    end
    -- Freeze both draw positions with the invitation. Late walking packets
    -- cannot reverse the initiator or change the opening shot.
    local function approach(w,data,initiator)
      if host then
        local a,b=w.me,w.peer
        local bias=w.journey and 32 or 0
        data=("%x%02x%02x%02x%02x"):format(initiator or 1,a.tx,a.ty,(b.x or a.tx)+bias,(b.y or a.ty)+bias)
      end
      local function n(i) return tonumber(data:sub(i,i+1),16) end
      local lead=tonumber(data:sub(1,1))
      if #data<9 or (lead~=1 and lead~=2) or not w.area.inside(n(2),n(4)) then return end
      local bias=w.journey and 32 or 0
      local gx,gy=n(6)-bias,n(8)-bias
      if not (w.area.locate or w.area.inside)(gx,gy) then return end
      local a,b=host and w.me or w.peer,host and w.peer or w.me
      w.approach={lead=lead,{x=n(2)*16,y=n(4)*16,face=a.face or a.facing},
        {x=gx*16,y=gy*16,face=b.face or b.facing}}
      return data:sub(1,9)
    end
    local function formation(data,enc)
      local w=t.walk
      if not host and not approach(w,data) then return false end
      local info=Trainers.formation.decode(w,data:sub(10))
      if not info then return false end
      if info.id then w.trainer=info else w.wild=info end
      if host then send("formation",tx.id,data) end
      w.round,w.pending=w.round+1,enc
      t.walkTx,t.challenge,t.handleInput=tx,true,nil
      tx={id=hash(tx.id..":field:"..data),rules="010"}
      shareTeam()
      return true
    end
    function t.fight(enc,rows,ghost)
      local w=t.walk
      if not w.hostPose() then return false end
      w.publish(0)
      local data=approach(w,nil,w.initiator)..Trainers.formation.encode(w,session,enc,rows,ghost)
      return formation(data,enc)
    end
    -- Only the host starts a battle. A visit and round collapse simultaneous
    -- steps or talk requests into one encounter with its own transaction.
    local function encounter(key,roster,wild,initiator)
      local walk=t.walk
      if t.stage~="walking" or not walk.ready or walk.encounterKey()~=key then return end
      local intro=approach(walk,initiator,host and initiator)
      if not intro then return end
      if roster then
        walk.trainer=Trainers.decode(walk,roster)
        if not walk.trainer then return end
        if host then send("trainer",tx.id,key..intro..roster) end
      else
        if host then wild=Trainers.habitats.roll(Trainers.policy,session,walk.area.id) end
        walk.wild=wild and Trainers.habitats.decode(wild,Trainers.policy,walk.area.id)
        if not walk.wild then return end
        if host then send("wild",tx.id,key..intro..wild) end
      end
      walk.round=walk.round+1
      t.walkTx,t.challenge,t.handleInput=tx,true,nil
      tx={id=hash(tx.id..(roster and ":trainer:"..roster or ":wild:"..wild)..key),rules="010"}
      if roster then show("trainer") else shareTeam() end
    end
    -- Story decisions are host input only. Keep both walkers suspended
    -- until the host has committed the reward and published the new flags.
    local function scene(key,event)
      if t.stage~="walking" or t.walk.encounterKey()~=key or not Trainers.story.available(t.walk,event) then return end
      if host then send("scene",tx.id,key..("%02x"):format(event)) end
      t.scene=Trainers.story.scenes[event]
      t.walk.round=t.walk.round+1
      t.walkTx,t.handleInput=tx,nil
      tx={id=hash(tx.id..":scene:"..key..":"..event),event=event}
      show("scene")
    end
    local function finishScene()
      if tx.ended then return notice("Walk ended.","Back in the Union Room.") end
      local state=Trainers.snapshot()
      t.walk.refresh(state)
      send("chapter",tx.id,state)
      resumeWalk("Adventure saved.")
    end
    local function battleEvent(op,data)
      if op=="team" and t.stage=="trainer" and not host then shareTeam() end
      if op=="join" and t.stage=="invite" then
        if data~=tx.rules then return cancel("Battle rules did not match.") end
        shareTeam()
      elseif op=="team" and t.stage=="sync" and not t.match then
        local ok,match=pcall(Match.new,game,s.choice,tx.id,tx.team,data,t.name,send,tx.rules,t.walk)
        if not ok then
          print("Union battle setup failed",match)
          return cancel("Could not load teams.")
        end
        t.match=match
        match.link=motion
        send("start",tx.id,match.digest)
      elseif op=="start" and t.stage=="sync" and t.match then
        if data~=t.match.digest then return cancel("Teams did not match.") end
        t.fieldViewOptions=function(w,h)return t.match.fieldViewOptions(w,h)end
        if t.journey then t.walk.battleMusic() end
        show("battle")
      elseif t.stage=="battle" then t.match.receive(op,data) end
    end
    local function review()
      if not (tx.mine and tx.theirs) then return show("waiting") end
      local a,b=hash(tx.mine),hash(tx.theirs)
      tx.digest=hash(tx.id..(host and a..b or b..a))
      show("review",2)
    end
    local function choose()
      local text,why=Offer.pack(session,t.cursor)
      if not text then t.error=why;return end
      tx.mine,tx.slot=text,t.cursor
      t.mine=party[t.cursor]
      send("offer",tx.id,text)
      review()
    end
    local function unchanged()
      return party[tx.slot]==t.mine and Offer.pack(session,tx.slot)==tx.mine
    end

    local function backup()
      local ok,written=pcall(game.backupUnionTrade,game)
      if ok and written==true then return true end
      cancel("Save backup failed.")
      return false
    end
    local function prepare()
      if not host or not tx.yes or not tx.peerYes or t.stage~="confirmed" then return end
      if not unchanged() then return cancel("Your party changed.") end
      if not backup() then return end
      -- Save an abort receipt first. A crash before the replacement save
      -- then has an unambiguous outcome. Only the hashes go to the guest.
      tx.abort=hash(motion.seed.."abort"..tx.digest)
      tx.commit=hash(motion.seed.."commit"..tx.digest)
      md.kantoTradeReceipts=md.kantoTradeReceipts or {}
      md.kantoTradeReceipts[tx.id]={op="abort",proof=tx.abort}
      persist(function()
        show("preparing")
        if s.lost then return lost() end
        send("prepare",tx.id,hash(tx.abort)..hash(tx.commit))
      end)
    end
    local function escrow(data)
      if not unchanged() then return cancel("Your party changed.") end
      if not backup() then return end
      md.kantoPendingTrade={id=tx.id,abort=data:sub(1,64),commit=data:sub(65),
        slot=tx.slot,sent=table.remove(party,tx.slot),incoming=tx.theirs}
      persist(function()
        show("pending")
        if s.lost then return lost() end
        send("ready",tx.id,tx.digest)
      end)
    end
    local function commit()
      if not unchanged() then
        send("abort",tx.id,tx.abort)
        return notice("Your party changed.","Trade cancelled.")
      end
      local mon=Offer.swap(session,tx.slot,tx.bundle)
      t.received=mon.name
      md.kantoTradeReceipts[tx.id]={op="commit",proof=tx.commit}
      persist(function()
        show("receipt")
        if s.lost then return lost() end
        send("commit",tx.id,tx.commit)
      end)
    end
    local function settle(p,op,proof)
      if hash(proof)~=p[op] then return end
      if #party>=6 then return notice("Trade pending.","Make party space, then rejoin.") end
      local bundle,why
      if op=="commit" then
        bundle,why=Offer.read(p.incoming,session)
        if not bundle then return notice("Trade pending.",why) end
      end
      local slot=math.min(p.slot,#party+1)
      table.insert(party,slot,p.sent)
      if bundle then t.received=Offer.swap(session,slot,bundle).name end
      md.kantoPendingTrade=nil
      persist(function()
        send("saved",p.id,hash(proof))
        if bundle then finish() else notice("Trade cancelled.","Your Pokemon is back. Game saved.") end
      end)
    end

    local function receive(e)
      local id,op,data=e.id,e.op,e.data
      local receipt=(md.kantoTradeReceipts or {})[id]
      local pending=md.kantoPendingTrade
      if op=="saved" then
        if receipt and hash(receipt.proof)==data then
          md.kantoTradeReceipts[id]=nil
          if tx and tx.id==id and t.stage=="receipt" then finish()
          elseif t.stage=="recover" and id==motion.peerPending then
            notice("Trade resolved.","Your friend has saved the result.")
          end
        end
        return
      elseif op=="commit" or op=="abort" then
        if pending and pending.id==id then settle(pending,op,data) end
        return
      elseif s.stage=="recovery" then return
      elseif op=="invite" or op=="challenge" or op=="walk" or op=="journey" then
        if seen[id] or receipt then return end
        if #recent>=128 then seen[table.remove(recent,1)]=nil end
        recent[#recent+1]=id
        seen[id]=true
        -- Crossed invitations always use the host's request.
        local crossed=t.stage=="invite" and not host
        if ((op=="walk" or op=="journey") and host) or pending or (not crossed and (t.stage or Hud.busy() or Player.moving or Union.state~="main")) then
          return send("cancel",id)
        end
        local peer=Union.playerAt(12-s.choice)
        if not peer then return send("cancel",id) end
        t.name=peer.name
        t.journey=op=="journey"
        t.adventure=op=="walk" or t.journey
        t.challenge=op=="challenge"
        t.friendlyFire=t.adventure and data=="1"
        t.rules=t.challenge and data or nil
        tx={id=id,rules=data}
        show("request",2)
        return
      end
      -- A trainer can end the walk while the other one's grass step is
      -- in flight. The walk ID remains valid throughout the child battle.
      if t.walkTx and id==t.walkTx.id and op=="walk_end" then
        if t.stage=="rewards" then tx.ended=true;return end
        return notice("Walk ended.","Back in the Union Room.")
      end
      if not tx or id~=tx.id then return end
      if t.walkTx then
        if op=="chapter" and not host and t.stage=="scene" and tonumber(data:sub(3,4),16)<=2 then
          t.walk.refresh(data)
          resumeWalk(Trainers.story.notice(t.walk,tx.event))
        elseif op=="settled" then tx.peerProof=data
        elseif op=="cancel" and t.stage=="rewards" then tx.ended=true
        elseif op=="cancel" then resumeWalk(tx.event and "Maybe later." or "Battle cancelled.") else battleEvent(op,data) end
        return
      end
      if op=="cancel" and not pending and t.stage~="receipt" then
        if t.adventure then notice("Invitation cancelled.","Back in the Union Room.")
        elseif t.challenge then notice("Battle cancelled.","Your party is unchanged.")
        else notice("Trade cancelled.","No Pokemon were exchanged.") end
      elseif t.adventure then
        if op=="walk_yes" and host and t.stage=="invite" then
          if data~=tx.rules then return cancel("Adventure rules changed.") end
          if t.journey then
            send("depart",id)
            startWalk("journey")
          else
            local mask=Trainers.snapshot()
            send("walk_start",id,mask)
            startWalk(mask)
          end
        elseif op=="depart" and not host and t.stage=="joining" and t.journey then
          startWalk("journey")
        elseif t.journey and op~="walk_end" then
          if t.walk and t.stage=="walking" then
            if not host and op=="formation" then
              t.walk.sync()
              t.walk.interrupt()
              t.walk.battlePending=nil
              if not formation(data) then send("cancel",hash(id..":field:"..data)) end
            end
          end
        elseif op=="rustle" and host and t.stage=="walking" then
          if t.walk.area.wild(tonumber(data:sub(17,18),16),tonumber(data:sub(19,20),16)) then
            encounter(data:sub(1,16),nil,nil,2)
          end
        elseif op=="wild" and not host and t.stage=="walking" then
          encounter(data:sub(1,16),nil,data:sub(26),data:sub(17,25))
        elseif op=="scene" and not host then
          scene(data:sub(1,16),tonumber(data:sub(17),16))
        elseif op=="walk_start" and not host and t.stage=="joining" then
          if tonumber(data:sub(3,4),16)<=2 then startWalk(data) else cancel("Invalid chapter.") end
        elseif op=="spot" and host and t.stage=="walking" then
          local npc=t.walk.trainers[tonumber(data:sub(17,19),16)]
          local x,y=tonumber(data:sub(20,21),16),tonumber(data:sub(22,23),16)
          if npc and npc.area==t.walk.area and not npc.beaten and t.walk.canChallenge(npc,x,y) then
            encounter(data:sub(1,16),Trainers.encode(session,npc.id),nil,2)
          end
        elseif op=="trainer" and not host and t.stage=="walking" then
          encounter(data:sub(1,16),data:sub(26),nil,data:sub(17,25))
        elseif op=="walk_end" and t.walk then
          notice("Walk ended.","Back in the Union Room.")
        end
      elseif t.challenge then battleEvent(op,data)
      elseif op=="accept" and t.stage=="invite" then
        show("party")
      elseif op=="offer" and not tx.theirs and (t.stage=="party" or t.stage=="waiting") then
        local bundle,why=Offer.read(data,session)
        if not bundle then return cancel(why) end
        tx.theirs,tx.bundle,t.theirs=data,bundle,bundle.mon
        if tx.mine then review() end
      elseif op=="confirm" and (t.stage=="review" or t.stage=="confirmed") then
        if data~=tx.digest then return cancel("Offers do not match.") end
        tx.peerYes=true
        prepare()
      elseif op=="prepare" and not host and t.stage=="confirmed" and tx.peerYes then
        escrow(data)
      elseif op=="ready" and host and t.stage=="preparing" and data==tx.digest then
        commit()
      end
    end

    -- Escrow may leave the guest with only one usable Pokemon. Recover at
    -- the desk, before the native two-member requirement for plaza entry.
    function t.recover()
      show("recover")
      if md.kantoPendingTrade and not motion.peerPending then return end
      local receipt=(md.kantoTradeReceipts or {})[motion.peerPending]
      if receipt and not md.kantoPendingTrade then
        send(receipt.op,motion.peerPending,receipt.proof)
      else
        notice("No matching receipt.","Rejoin the original trading partner.")
      end
    end

    -- The HUD also calls update on its top layer. Only the room pumps this clock.
    function t.pump(dt)
      -- Native shops and storage own their stack until the player closes
      -- them. Leave a pending formation and team in order, and take the
      -- party snapshot only after any held Pokemon is back in a slot.
      local w=t.stage=="walking" and t.journey and not host and t.walk
      if w and w.personal() then
        local e=motion.events[1]
        w.battlePending=e and e.op=="formation"
        w.ending=s.lost or e and e.op=="walk_end"
        w.update(dt)
        return
      end
      if s.lost then
        if t.stage=="rewards" then return end
        if not t.disconnected then t.disconnected=true;lost() end
        return
      end
      if t.retry then return end
      while #motion.events>0 and not t.retry do receive(table.remove(motion.events,1)) end
      if not t.stage then return end
      if t.match and (t.stage=="rewards" or t.stage=="settled") then t.match.hold(dt) end
      if t.stage=="rewards" then return end
      if t.stage=="scene" and not host then return end
      if t.stage=="settled" then
        if tx.ended then return notice("Walk ended.","Back in the Union Room.") end
        if tx.peerProof==tx.proof and t.match.returnStep(dt) then resumeWalk(tx.title) end
        return
      end
      if t.stage=="walking" then
        local action,npc=t.walk.update(dt)
        if action=="scene" and host then
          scene(t.walk.encounterKey(),npc)
        elseif action=="trainer" then
          local key,a=t.walk.encounterKey(),t.walk.me
          if host then encounter(key,Trainers.encode(session,npc.id))
          else send("spot",tx.id,key..("%03x%02x%02x"):format(npc.id,a.x,a.y)) end
        elseif action=="wild" then
          local key=t.walk.encounterKey()
          if host then encounter(key) else send("rustle",tx.id,key..("%02x%02x"):format(t.walk.me.x,t.walk.me.y)) end
        elseif action=="leave" then
          send("walk_end",tx.id)
          notice("Walk ended.","Back in the Union Room.")
        end
        return
      end
      if t.stage=="battle" then
        local title,detail=t.match.update(dt,motion.inputs)
        if title then
          if not t.match.result or t.match.failed then send("cancel",tx.id) end
          if t.walkTx and t.match.result and not t.match.failed and t.match.peerResult==t.match.result then
            settleBattle(title)
          elseif t.walkTx then resumeWalk(title) else notice(title,detail) end
        end
        return
      end
      -- Personal windows can remain open indefinitely. Connection loss is
      -- still handled above, but reading an NPC page is not a failed sync.
      if t.journey and host and t.stage=="sync" and not t.match then
        local p=motion.fieldPose
        if p and p.walk==t.walkTx.id and p.field and p.field:match("^1[01]%x%x%x%x$") then
          t.since=love.timer.getTime()
          return
        end
      end
      local elapsed=love.timer.getTime()-t.since
      if t.stage=="recover" and elapsed>15 then
        notice("Trade pending.","Rejoin the original trading partner.")
      elseif tx and elapsed>90 then
        if t.stage=="receipt" or t.stage=="pending" then lost()
        else cancel(t.challenge and "Battle timed out." or t.adventure and "Invitation timed out." or "Trade timed out.") end
      end
    end

    function t.press(k,pad)
      t.pad=pad
      local back=k=="escape" or k=="backspace" or (pad and k=="b")
      local ok=k=="return" or k=="kpenter" or k=="space" or k=="z" or (pad and k=="a")
      local stage=t.stage
      -- The host may still be tapping B through the native challenge dialogue.
      if stage=="rewards" or stage=="sync" and t.journey then return end
      if stage=="scene" then
        if not host then
          if back then
            send("walk_end",t.walkTx.id)
            notice("Walk ended.","Back in the Union Room.")
          end
        elseif back then cancel("Maybe later.")
        elseif ok then
          local record={id=tx.id,scene=tx.event,host=true,choice=t.cursor}
          show("rewards")
          Rewards.start(game,record,t.fieldViewOptions,finishScene)
        elseif t.scene[5] and (k=="up" or k=="down" or k=="dpup" or k=="dpdown" or k=="w" or k=="s") then
          t.cursor=3-t.cursor
        end
        return
      end
      if stage=="trainer" then
        if host and ok then shareTeam() elseif back then cancel("Battle cancelled.") end
        return
      end
      if stage=="settled" then
        if back and not t.match.returning and love.timer.getTime()-t.since>.75 then
          send("walk_end",t.walkTx.id)
          notice("Walk ended.","Back in the Union Room.")
        end
        return
      end
      if stage=="retry" then
        if ok then persist(t.retry) end
        return
      end
      if stage=="notice" then if ok or back then t.close() end;return end
      if stage=="preparing" or stage=="pending" or stage=="receipt" or stage=="recover" then return end
      if back or (stage=="preview" and ok and t.cursor==2) then
        if stage=="preview" then t.adventure,t.journey,t.friendlyFire=nil,nil,nil;show("talk",4)
        elseif stage=="rules" then show("talk",3)
        elseif stage=="talk" then t.close() else cancel() end
        return
      end
      if stage=="preview" and k=="x" then
        t.friendlyFire=not t.friendlyFire
        return
      end
      local n=({talk=host and 5 or 4,preview=2,rules=4,request=2,party=#party,review=2})[stage]
      if not n then return end
      local delta=({up=-1,down=1,left=-1,right=1,dpup=-1,dpdown=1,dpleft=-1,dpright=1,
        w=-1,s=1,a=-1,d=1})[k]
      if stage=="rules" then
        local i=t.cursor
        local horizontal=k=="left" or k=="right" or k=="dpleft" or k=="dpright" or k=="a" or k=="d"
        if i<=3 and (horizontal or ok) then
          local value=t.rules:sub(i,i)=="1" and "0" or "1"
          t.rules=t.rules:sub(1,i-1)..value..t.rules:sub(i+1)
          return
        elseif ok then return invite(true)
        elseif horizontal then return end
      end
      if delta and not ok then
        t.cursor=(t.cursor-1+delta)%n+1
        t.error=nil
        return
      end
      if not ok then return end
      if stage=="talk" then
        if t.cursor==1 then
          t.close()
          Union.partnerId=t.index
          Union.printAndExit(t.name.." is here!",t.index)
        elseif t.cursor==2 then invite(false)
        elseif t.cursor==3 then
          t.rules="010" -- Trainer kit, held items, level equalization.
          show("rules")
        elseif host and t.cursor==4 then
          t.adventure,t.journey,t.friendlyFire=true,true,false
          show("preview")
        else t.close() end
      elseif stage=="preview" then
        invite(false)
      elseif stage=="party" then choose()
      elseif t.cursor==2 then cancel()
      elseif stage=="request" then
        if t.adventure then send("walk_yes",tx.id,tx.rules);show("joining")
        elseif t.challenge then send("join",tx.id,tx.rules);shareTeam()
        else send("accept",tx.id);show("party") end
      elseif stage=="review" then
        tx.yes=true
        send("confirm",tx.id,tx.digest)
        show("confirmed")
        prepare()
      end
    end
    function t.render(...) return draw(t,...) end
    return t
  end
end
