import QtQuick
import QtTest
import "../../contents/ui/playbackBatch.js" as Batch

Item {
    TestCase {
        name:"PlaybackBatch"
        function test_nested(){
            var batch=Batch.create(), writes=0, published=0, current="a"
            function flush(flags){
                compare(flags.configuration,3)
                compare(flags.snapshot,2)
                compare(flags.library,1)
                compare(current,"c")
                writes++
                published++
            }
            verify(!Batch.defer(batch,"configuration"))
            var value=Batch.run(batch,function(){
                Batch.defer(batch,"configuration")
                Batch.defer(batch,"snapshot")
                current="b"
                Batch.run(batch,function(){
                    Batch.defer(batch,"configuration")
                    Batch.defer(batch,"library")
                    current="c"
                },flush)
                Batch.defer(batch,"configuration")
                Batch.defer(batch,"snapshot")
                compare(writes,0)
                return 42
            },flush)
            compare(value,42)
            compare(writes,1)
            compare(published,1)
            compare(batch.depth,0)
            compare(Object.keys(batch.pending).length,0)
        }
        function test_exception(){
            var batch=Batch.create(),writes=0,threw=false
            try{
                Batch.run(batch,function(){
                    Batch.defer(batch,"configuration")
                    throw Error("interrupted")
                },function(flags){compare(flags.configuration,1);writes++})
            }catch(e){threw=true}
            verify(threw)
            compare(writes,1)
            compare(batch.depth,0)
            verify(!Batch.defer(batch,"configuration"))
        }
    }
}
